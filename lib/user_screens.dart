import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data.dart';
import 'period.dart';
import 'widgets.dart';

class Cart extends ChangeNotifier {
  final Map<String, int> qty = {};
  int of(String id) => qty[id] ?? 0;
  void add(String id) {
    qty[id] = of(id) + 1;
    notifyListeners();
  }

  void sub(String id) {
    if (of(id) > 0) {
      qty[id] = of(id) - 1;
      notifyListeners();
    }
  }

  void clear() {
    qty.clear();
    notifyListeners();
  }
}

class UserShell extends StatelessWidget {
  const UserShell({super.key});
  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => Cart()),
      ChangeNotifierProvider(create: (_) => Period()),
    ],
    child: const _UserBody(),
  );
}

class _UserBody extends StatefulWidget {
  const _UserBody();
  @override
  State<_UserBody> createState() => _UserBodyState();
}

class _UserBodyState extends State<_UserBody> {
  int i = 0;
  StreamSubscription? sub;
  final seen = <String, String>{};
  bool first = true;

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    sub = s.requestsFor(s.profile!.department).listen((list) {
      for (final r in list) {
        final old = seen[r.id];
        if (!first && old != null && old != r.status && s.notify && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text('${r.summary}: ${r.status}'),
              action:
                  r.status == 'Done' && r.rating == null && r.uid == s.user?.uid
                  ? SnackBarAction(
                      label: 'Rate',
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => RateDialog(r),
                      ),
                    )
                  : null,
            ),
          );
        }
        seen[r.id] = r.status;
      }
      first = false;
    }, onError: (_) {});
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  void go(int n) => setState(() => i = n);

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(go: go),
      OrderPage(go: go),
      const RequestsPage(),
      const BillingPage(),
      const ProfilePage(),
    ];
    return Scaffold(
      body: pages[i],
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Order',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt),
            label: 'Requests',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Billing',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  final void Function(int) go;
  const HomePage({super.key, required this.go});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = s.profile!;
    return StreamBuilder<List<Req>>(
      stream: s.requestsFor(p.department),
      builder: (c, snap) {
        final list = snap.data ?? [];
        final total = monthDone(list).fold<int>(0, (a, r) => a + r.total);
        return PageList(
          small: '${p.department} · Sampaguita Tower',
          title: 'Hi, ${p.name.split(' ').first}!',
          children: [
            GradCard(
              label: 'Your bill this month',
              amount: peso(total),
              sub: 'Delivery is always free',
            ),
            FilledButton.icon(
              onPressed: () => go(1),
              icon: const Icon(Icons.add),
              label: const Text('Make a new order'),
            ),
            const SizedBox(height: 12),
            const SectionTitle('Quick order'),
            StreamBuilder<List<Service>>(
              stream: s.services(),
              builder: (c, ss) {
                final sv = (ss.data ?? []).take(4).toList();
                if (sv.isEmpty) {
                  return const Panel(
                    child: Text(
                      'No services yet. Please ask the admin to add them.',
                    ),
                  );
                }
                return GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.25,
                  children: sv
                      .map(
                        (x) => InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            c.read<Cart>().add(x.id);
                            go(1);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: c.appSurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: c.appBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                CircleAvatar(
                                  backgroundColor: c.appPrimaryContainer,
                                  child: Icon(iconFor(x.icon), color: kPrimary),
                                ),
                                Text(
                                  x.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  peso(x.price),
                                  style: const TextStyle(
                                    color: kPrimary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            TextButton(
              onPressed: () => go(1),
              child: const Text('See all services'),
            ),
            const SizedBox(height: 8),
            const SectionTitle('Latest request'),
            if (list.isEmpty)
              const Panel(
                child: Text(
                  'No requests yet. Tap "Make a new order" to start.',
                ),
              )
            else
              ReqCard(list.first),
          ],
        );
      },
    );
  }
}

class OrderPage extends StatefulWidget {
  final void Function(int) go;
  const OrderPage({super.key, required this.go});
  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  int floor = 1;
  final roomC = TextEditingController();
  final noteC = TextEditingController();
  DateTime? picked;
  bool sending = false, sent = false;

  @override
  void dispose() {
    roomC.dispose();
    noteC.dispose();
    super.dispose();
  }

  void snack(String m) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(behavior: SnackBarBehavior.floating, content: Text(m)),
  );

  Future<void> pick() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (t == null) return;
    setState(() => picked = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> send(List<Service> sv) async {
    if (sending) return;
    final cart = context.read<Cart>();
    final app = context.read<AppState>();
    final items = sv
        .where((x) => cart.of(x.id) > 0)
        .map(
          (x) => OrderItem(
            serviceId: x.id,
            name: x.name,
            price: x.price,
            qty: cart.of(x.id),
          ),
        )
        .toList();
    if (items.isEmpty) {
      snack('Step 2: please add at least one service.');
      return;
    }
    if (roomC.text.trim().isEmpty) {
      snack('Step 1: please type your room or area.');
      return;
    }
    if (picked == null) {
      snack('Step 3: please pick a date and time.');
      return;
    }
    setState(() => sending = true);
    try {
      await app.submitRequest(
        floor,
        roomC.text.trim(),
        items,
        picked!,
        noteC.text.trim(),
      );
      cart.clear();
      roomC.clear();
      noteC.clear();
      picked = null;
      sent = true;
    } catch (e) {
      snack(errMsg(e));
    }
    if (mounted) setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) {
    if (sent) {
      return PageList(
        small: 'Order',
        title: 'Request sent',
        children: [
          const SizedBox(height: 30),
          Center(
            child: CircleAvatar(
              radius: 44,
              backgroundColor: kGreen,
              child: Icon(Icons.check, color: Colors.white, size: 52),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'We got your request!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'You will see an alert when its status changes.',
              style: TextStyle(color: context.appMuted),
            ),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: () {
              setState(() => sent = false);
              widget.go(2);
            },
            child: const Text('Track my request'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => setState(() => sent = false),
            child: const Text('Order again'),
          ),
        ],
      );
    }
    final s = context.read<AppState>();
    final cart = context.watch<Cart>();
    return StreamBuilder<List<Service>>(
      stream: s.services(),
      builder: (c, snap) {
        final sv = snap.data ?? [];
        final total = sv.fold<int>(0, (a, x) => a + x.price * cart.of(x.id));
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: PageList(
            small: 'Order',
            title: 'New order',
            children: [
              const SectionTitle('Where should we go?', step: 1),
              Panel(
                child: Row(
                  children: [
                    SizedBox(
                      width: 110,
                      child: DropdownButtonFormField<int>(
                        initialValue: floor,
                        decoration: const InputDecoration(labelText: 'Floor'),
                        items: List.generate(
                          15,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text('${i + 1}'),
                          ),
                        ),
                        onChanged: (v) => setState(() => floor = v ?? 1),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: roomC,
                        decoration: const InputDecoration(
                          labelText: 'Room or area',
                          hintText: 'Example: 3B pantry',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SectionTitle('What do you need?', step: 2),
              if (sv.isEmpty)
                Panel(
                  child: Text(
                    'No services yet. Please ask the admin to add them.',
                  ),
                ),
              ...sv.map(
                (x) => Panel(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: context.appPrimaryContainer,
                        child: Icon(iconFor(x.icon), color: kPrimary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              x.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              x.desc,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.appMuted,
                              ),
                            ),
                            Text(
                              peso(x.price),
                              style: const TextStyle(
                                color: kPrimary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: () => cart.sub(x.id),
                        icon: const Icon(Icons.remove),
                      ),
                      SizedBox(
                        width: 30,
                        child: Text(
                          '${cart.of(x.id)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      IconButton.filled(
                        onPressed: () => cart.add(x.id),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
              ),
              const SectionTitle('When?', step: 3),
              Panel(
                child: Column(
                  children: [
                    OutlinedButton.icon(
                      onPressed: pick,
                      icon: const Icon(Icons.event),
                      label: Text(
                        picked == null ? 'Pick date and time' : when(picked!),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: noteC,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Note (optional)',
                        hintText: 'Example: dripping faucet in the pantry',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            decoration: BoxDecoration(
              color: context.appSurface,
              border: Border(top: BorderSide(color: context.appBorder)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Total', style: TextStyle(color: context.appMuted)),
                      Text(
                        peso(total),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: FilledButton(
                      onPressed: sending ? null : () => send(sv),
                      child: sending
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Send request'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class RequestsPage extends StatelessWidget {
  const RequestsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return StreamBuilder<List<Req>>(
      stream: s.requestsFor(s.profile!.department),
      builder: (c, snap) {
        final list = snap.data ?? [];
        return PageList(
          small: 'Track your orders',
          title: 'My requests',
          children: [
            if (list.isEmpty)
              const Empty(Icons.inbox_outlined, 'No requests yet'),
            ...list.map((r) => ReqCard(r, action: rateButton(c, r))),
          ],
        );
      },
    );
  }
}

Widget? rateButton(BuildContext context, Req request) {
  if (request.status != 'Done' ||
      request.rating != null ||
      request.uid != context.read<AppState>().user?.uid) {
    return null;
  }
  return OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 16),
    ),
    onPressed: () =>
        showDialog<void>(context: context, builder: (_) => RateDialog(request)),
    icon: const Icon(Icons.star_border, color: kStar),
    label: const Text('Rate delivery'),
  );
}

class RateDialog extends StatefulWidget {
  final Req request;
  const RateDialog(this.request, {super.key});

  @override
  State<RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<RateDialog> {
  int stars = 0;
  final comment = TextEditingController();
  bool saving = false;
  String? error;

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    setState(() {
      saving = true;
      error = null;
    });
    final app = context.read<AppState>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await app.rate(widget.request.id, stars, comment.text.trim());
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Thank you for your feedback!')),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          error = errMsg(e);
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rate this delivery'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.request.summary, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  padding: EdgeInsets.zero,
                  iconSize: 40,
                  onPressed: saving ? null : () => setState(() => stars = i),
                  icon: Icon(
                    i <= stars ? Icons.star : Icons.star_border,
                    color: kStar,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: comment,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'Comment (optional)',
              hintText: 'Tell us how it went',
            ),
          ),
          if (error != null) ...[const SizedBox(height: 10), ErrorBox(error!)],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('Not now'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
        onPressed: saving || stars == 0 ? null : submit,
        child: const Text('Submit'),
      ),
    ],
  );
}

class BillingPage extends StatelessWidget {
  const BillingPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final per = context.watch<Period>();
    final p = s.profile!;
    return StreamBuilder<List<Req>>(
      stream: s.requestsFor(p.department),
      builder: (c, snap) {
        final done = doneIn(snap.data ?? [], per);
        final total = done.fold<int>(0, (a, r) => a + r.total);
        return PageList(
          small: p.department,
          title: 'Billing',
          children: [
            const PeriodBar(),
            const SizedBox(height: 14),
            GradCard(
              label: 'Total · ${per.fullLabel}',
              amount: peso(total),
              sub:
                  '${done.length} completed request${done.length == 1 ? '' : 's'}',
            ),
            const SectionTitle('History'),
            if (done.isEmpty)
              const Empty(
                Icons.receipt_long_outlined,
                'Nothing completed in this period',
              ),
            ...done.map(
              (r) => Panel(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.summary,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            when(r.doneAt),
                            style: TextStyle(
                              fontSize: 12,
                              color: context.appMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      peso(r.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class ProfilePage extends StatelessWidget {
  final bool showPageHeader;
  const ProfilePage({super.key, this.showPageHeader = true});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final p = s.profile;
    if (p == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return PageList(
      small: 'Account',
      title: 'Profile',
      showHeader: showPageHeader,
      showAccountAction: false,
      children: [
        Panel(
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: kPrimary,
                child: Text(
                  p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 20),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      p.department,
                      style: TextStyle(color: context.appMuted),
                    ),
                    Text(
                      p.email,
                      style: TextStyle(color: context.appMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const AppearanceButton(),
        Panel(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Status alerts',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text('Tell me when my request changes'),
            value: s.notify,
            onChanged: s.setNotify,
          ),
        ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Building',
                style: TextStyle(fontSize: 12, color: context.appMuted),
              ),
              Text(
                'Sampaguita Tower',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 10),
              Text(
                'Service provider',
                style: TextStyle(fontSize: 12, color: context.appMuted),
              ),
              Text(
                'BlueDrop Water Station',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        OutlinedButton.icon(
          onPressed: () async {
            try {
              await s.logout();
              if (context.mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(errMsg(e))));
              }
            }
          },
          icon: const Icon(Icons.logout),
          label: const Text('Log out'),
        ),
      ],
    );
  }
}

class ProfileRoute extends StatelessWidget {
  const ProfileRoute({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: const ProfilePage(showPageHeader: false),
  );
}
