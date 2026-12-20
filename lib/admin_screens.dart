import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'charts.dart';
import 'data.dart';
import 'pdf_export.dart';
import 'period.dart';
import 'widgets.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int i = 0;
  @override
  Widget build(BuildContext context) {
    const pages = [
      DashboardPage(),
      AdminRequestsPage(),
      AdminBillingPage(),
      ServicesPage(),
      UsersPage(),
    ];
    return ChangeNotifierProvider(
      create: (_) => Period(),
      child: Scaffold(
        body: pages[i],
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (n) => setState(() => i = n),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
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
              icon: Icon(Icons.water_drop_outlined),
              selectedIcon: Icon(Icons.water_drop),
              label: 'Services',
            ),
            NavigationDestination(
              icon: Icon(Icons.group_outlined),
              selectedIcon: Icon(Icons.group),
              label: 'Users',
            ),
          ],
        ),
      ),
    );
  }
}

Widget? statusButton(BuildContext c, Req r) {
  if (r.status == 'Done') return null;
  final isNew = r.status == 'Received';
  return FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 16),
    ),
    onPressed: () async {
      try {
        await c.read<AppState>().setStatus(r.id, isNew ? 'On the way' : 'Done');
      } catch (e) {
        if (c.mounted) {
          ScaffoldMessenger.of(c)
              .showSnackBar(SnackBar(content: Text(errMsg(e))));
        }
      }
    },
    child: Text(isNew ? 'Mark on the way' : 'Mark done'),
  );
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  Widget stat(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) => Expanded(
    child: Container(
      margin: const EdgeInsets.all(5),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          Text(label, style: TextStyle(color: context.appText)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final per = context.watch<Period>();
    return StreamBuilder<List<Req>>(
      stream: s.allRequests(),
      builder: (c, snap) {
        final all = snap.data ?? [];
        final inPeriod = all.where((r) => per.has(r.createdAt)).toList();
        int n(String st) => inPeriod.where((r) => r.status == st).length;
        final done = doneIn(all, per);
        final revenue = done.fold<int>(0, (a, r) => a + r.total);
        final rated = done.where((r) => r.rating != null).toList();
        final double? averageRating = rated.isEmpty
            ? null
            : rated.fold<int>(0, (total, r) => total + r.rating!) /
                  rated.length;

        // revenue by department
        final byDept = <String, int>{for (final d in departments) d: 0};
        for (final r in done) {
          byDept[r.department] = (byDept[r.department] ?? 0) + r.total;
        }
        // most ordered services
        final svc = <String, int>{};
        for (final r in inPeriod) {
          for (final i in r.items) {
            svc[i.name] = (svc[i.name] ?? 0) + i.qty;
          }
        }
        final top = svc.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        final todo = all.where((r) => r.status != 'Done').toList();
        return PageList(
          small: 'Admin · Sampaguita Tower',
          title: 'Dashboard',
          children: [
            const PeriodBar(),
            const SizedBox(height: 10),
            Row(
              children: [
                stat(
                  context,
                  'Received',
                  '${n('Received')}',
                  Icons.schedule,
                  kAmber,
                ),
                stat(
                  context,
                  'On the way',
                  '${n('On the way')}',
                  Icons.local_shipping_outlined,
                  kPrimary,
                ),
              ],
            ),
            Row(
              children: [
                stat(
                  context,
                  'Completed',
                  '${done.length}',
                  Icons.check_circle_outline,
                  kGreen,
                ),
                stat(
                  context,
                  'Revenue',
                  peso(revenue),
                  Icons.payments_outlined,
                  context.appText,
                ),
              ],
            ),
            Row(
              children: [
                stat(
                  context,
                  'Average rating',
                  averageRating?.toStringAsFixed(1) ?? '-',
                  Icons.star_outline,
                  kAmber,
                ),
                stat(
                  context,
                  'Proof photos',
                  '${done.where((r) => r.hasProof).length}',
                  Icons.photo_camera_outlined,
                  kPrimary,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ChartPanel(
              title: 'Revenue',
              subtitle: 'Completed requests · ${per.fullLabel}',
              child: RevenueChart(buildTrend(per, done)),
            ),
            ChartPanel(
              title: 'Requests by status',
              subtitle: per.fullLabel,
              child: StatusDonut(n('Received'), n('On the way'), n('Done')),
            ),
            ChartPanel(
              title: 'Revenue by department',
              subtitle: per.fullLabel,
              child: HBars(byDept.entries.toList()),
            ),
            ChartPanel(
              title: 'Most ordered services',
              subtitle: 'Quantity · ${per.fullLabel}',
              child: HBars(top.take(5).toList(), money: false),
            ),
            const SectionTitle('Needs action'),
            if (todo.isEmpty) const Empty(Icons.task_alt, 'All caught up!'),
            ...todo.map(
              (r) => ReqCard(r, showDept: true, action: statusButton(c, r)),
            ),
          ],
        );
      },
    );
  }
}

class AdminRequestsPage extends StatefulWidget {
  const AdminRequestsPage({super.key});
  @override
  State<AdminRequestsPage> createState() => _AdminRequestsPageState();
}

class _AdminRequestsPageState extends State<AdminRequestsPage> {
  String filter = 'All';
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final per = context.watch<Period>();
    return StreamBuilder<List<Req>>(
      stream: s.allRequests(),
      builder: (c, snap) {
        final all = (snap.data ?? [])
            .where((r) => per.has(r.createdAt))
            .toList();
        final list = filter == 'All'
            ? all
            : all.where((r) => r.status == filter).toList();
        return PageList(
          small: 'Admin',
          title: 'All requests',
          children: [
            const PeriodBar(),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['All', 'Received', 'On the way', 'Done']
                    .map(
                      (f) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(f),
                          selected: filter == f,
                          onSelected: (_) => setState(() => filter = f),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              const Empty(Icons.inbox_outlined, 'No requests here'),
            ...list.map(
              (r) => ReqCard(r, showDept: true, action: statusButton(c, r)),
            ),
          ],
        );
      },
    );
  }
}

class AdminBillingPage extends StatelessWidget {
  const AdminBillingPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final per = context.watch<Period>();
    return StreamBuilder<List<Req>>(
      stream: s.allRequests(),
      builder: (c, snap) {
        final done = doneIn(snap.data ?? [], per);
        final by = <String, List<Req>>{for (final d in departments) d: []};
        for (final r in done) {
          by.putIfAbsent(r.department, () => []).add(r);
        }
        final total = done.fold<int>(0, (a, r) => a + r.total);
        return PageList(
          small: 'Admin',
          title: 'Billing',
          children: [
            const PeriodBar(),
            const SizedBox(height: 14),
            GradCard(
              label: 'One bill for BlueDrop Water Station · ${per.fullLabel}',
              amount: peso(total),
              sub:
                  '${done.length} completed request${done.length == 1 ? '' : 's'}',
            ),
            ...by.entries.map((e) {
              final t = e.value.fold<int>(0, (a, r) => a + r.total);
              return Panel(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.key,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            '${e.value.length} completed',
                            style: TextStyle(fontSize: 12, color: c.appMuted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      peso(t),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 4),
            FilledButton.icon(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () async {
                try {
                  await exportBillPdf(
                    period: per.fullLabel,
                    byDept: by,
                    done: done,
                  );
                } catch (e) {
                  if (c.mounted) {
                    ScaffoldMessenger.of(c).showSnackBar(
                      SnackBar(content: Text('Could not make the PDF: $e')),
                    );
                  }
                }
              },
              label: const Text('Export bill as PDF'),
            ),
          ],
        );
      },
    );
  }
}

class _ServiceDraft {
  final Key key = UniqueKey();
  final TextEditingController name, description, price;
  String? id;
  String icon;

  _ServiceDraft({
    this.id,
    String name = '',
    String description = '',
    String price = '',
    this.icon = 'wrench',
  }) : name = TextEditingController(text: name),
       description = TextEditingController(text: description),
       price = TextEditingController(text: price);

  void dispose() {
    name.dispose();
    description.dispose();
    price.dispose();
  }
}

class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});

  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  List<_ServiceDraft> rows = [];
  final deleted = <String>[];
  bool loading = true, dirty = false, saving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    for (final row in rows) {
      row.dispose();
    }
    super.dispose();
  }

  void snack(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
  );

  void disposeLater(List<_ServiceDraft> oldRows) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final row in oldRows) {
        row.dispose();
      }
    });
  }

  Future<void> load({bool propagateErrors = false}) async {
    try {
      final services = await context.read<AppState>().services().first;
      if (!mounted) return;
      final oldRows = rows;
      setState(() {
        rows = services
            .map(
              (service) => _ServiceDraft(
                id: service.id,
                name: service.name,
                description: service.desc,
                price: '${service.price}',
                icon: service.icon,
              ),
            )
            .toList();
        deleted.clear();
        dirty = false;
        loading = false;
      });
      disposeLater(oldRows);
    } catch (e) {
      if (!mounted) return;
      setState(() => loading = false);
      if (propagateErrors) rethrow;
      snack(errMsg(e));
    }
  }

  void markDirty() {
    if (!dirty) setState(() => dirty = true);
  }

  Future<void> save() async {
    for (final row in rows) {
      if (row.name.text.trim().isEmpty) {
        snack('Every service needs a name.');
        return;
      }
      final price = int.tryParse(row.price.text.trim());
      if (price == null || price < 0) {
        snack('Check the price of "${row.name.text.trim()}".');
        return;
      }
    }

    setState(() => saving = true);
    try {
      final ids = await context.read<AppState>().saveServices(
        rows
            .map(
              (row) => {
                'id': row.id,
                'name': row.name.text.trim(),
                'desc': row.description.text.trim(),
                'price': int.parse(row.price.text.trim()),
                'icon': row.icon,
              },
            )
            .toList(),
        deleted,
      );
      for (var i = 0; i < rows.length; i++) {
        rows[i].id = ids[i];
      }
      await load(propagateErrors: true);
      if (mounted) snack('All changes saved.');
    } catch (e) {
      if (mounted) snack(errMsg(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> addDefaults() async {
    if (dirty || saving) {
      if (dirty) snack('Please save your changes first.');
      return;
    }
    setState(() => saving = true);
    try {
      final count = await context.read<AppState>().seedServices();
      await load(propagateErrors: true);
      if (mounted) snack('$count service(s) added.');
    } catch (e) {
      if (mounted) snack(errMsg(e));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget rowCard(_ServiceDraft row) => Panel(
    key: row.key,
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: row.icon,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Icon'),
                items: serviceIcons.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Row(
                          children: [
                            Icon(iconFor(entry.key), color: kPrimary, size: 20),
                            const SizedBox(width: 8),
                            Text(entry.value),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: saving
                    ? null
                    : (value) {
                        if (value == null) return;
                        setState(() {
                          row.icon = value;
                          dirty = true;
                        });
                      },
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Remove',
              onPressed: saving
                  ? null
                  : () {
                      setState(() {
                        if (row.id != null) deleted.add(row.id!);
                        rows.remove(row);
                        dirty = true;
                      });
                      disposeLater([row]);
                    },
              icon: const Icon(Icons.delete_outline, color: kRed),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: row.name,
          enabled: !saving,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => markDirty(),
          decoration: const InputDecoration(labelText: 'Service name'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: row.description,
          enabled: !saving,
          onChanged: (_) => markDirty(),
          decoration: const InputDecoration(labelText: 'Short description'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: row.price,
          enabled: !saving,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (_) => markDirty(),
          decoration: const InputDecoration(
            labelText: 'Price',
            prefixText: '₱ ',
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PageList(
        small: 'Admin · Prices',
        title: 'Services',
        children: [
          Text(
            'Edit services, then save all your changes. New prices apply to new requests only.',
            style: TextStyle(color: context.appMuted),
          ),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            Panel(
              child: Column(
                children: [
                  const Text('No services yet.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: saving ? null : addDefaults,
                    child: const Text('Add the 10 default services'),
                  ),
                ],
              ),
            ),
          ...rows.map(rowCard),
          OutlinedButton.icon(
            onPressed: saving
                ? null
                : () => setState(() {
                    rows.add(_ServiceDraft());
                    dirty = true;
                  }),
            icon: const Icon(Icons.add),
            label: const Text('Add a service'),
          ),
          if (rows.isNotEmpty &&
              rows.length < AppState.defaultServices.length) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: saving ? null : addDefaults,
              icon: const Icon(Icons.playlist_add),
              label: const Text('Add missing default services'),
            ),
          ],
          const SizedBox(height: 20),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        decoration: BoxDecoration(
          color: context.appSurface,
          border: Border(top: BorderSide(color: context.appBorder)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dirty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text(
                    'You have unsaved changes',
                    style: TextStyle(
                      color: kAmber,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              FilledButton(
                onPressed: dirty && !saving ? save : null,
                child: saving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save all changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UsersPage extends StatelessWidget {
  const UsersPage({super.key});

  Widget tile(BuildContext context, AppUser u) => Panel(
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: context.appPrimaryContainer,
          child: Text(
            u.name.isEmpty ? '?' : u.name[0].toUpperCase(),
            style: const TextStyle(
              color: kPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(u.department, style: TextStyle(color: context.appMuted)),
              Text(
                u.email,
                style: TextStyle(fontSize: 12, color: context.appMuted),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return StreamBuilder<List<AppUser>>(
      stream: s.allUsers(),
      builder: (c, snap) {
        final all = snap.data ?? [];
        final depts = all.where((u) => u.role == 'user').toList();
        final staff = all.where((u) => u.role == 'staff').toList();
        return PageList(
          small: 'Admin',
          title: 'Users',
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.person_add_alt),
              onPressed: () => showDialog(
                context: context,
                builder: (_) => const _AddUserDialog(),
              ),
              label: const Text('Add user'),
            ),
            const SizedBox(height: 16),
            const SectionTitle('Department users'),
            if (depts.isEmpty)
              const Empty(Icons.group_outlined, 'No department users yet'),
            ...depts.map((u) => tile(context, u)),
            const SectionTitle('Staff'),
            if (staff.isEmpty)
              const Empty(Icons.badge_outlined, 'No staff yet'),
            ...staff.map((u) => tile(context, u)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => s.logout(),
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
            ),
          ],
        );
      },
    );
  }
}

class _AddUserDialog extends StatefulWidget {
  const _AddUserDialog();
  @override
  State<_AddUserDialog> createState() => _AddUserDialogState();
}

class _AddUserDialogState extends State<_AddUserDialog> {
  final nameC = TextEditingController();
  final emailC = TextEditingController();
  final passC = TextEditingController();
  String dept = departments.first;
  String role = 'user';
  bool saving = false;
  String? error;

  @override
  void dispose() {
    nameC.dispose();
    emailC.dispose();
    passC.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (nameC.text.trim().isEmpty ||
        !emailC.text.contains('@') ||
        passC.text.length < 6) {
      setState(
        () => error = 'Fill in all fields. Password needs 6+ characters.',
      );
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await context.read<AppState>().addUser(
        nameC.text.trim(),
        role == 'staff' ? 'BlueDrop Water Station' : dept,
        emailC.text,
        passC.text,
        role: role,
      );
      if (mounted) Navigator.pop(context);
      return;
    } catch (e) {
      if (mounted) setState(() => error = errMsg(e));
    }
    if (mounted) setState(() => saving = false);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add user'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: role,
            decoration: const InputDecoration(labelText: 'Role'),
            items: const [
              DropdownMenuItem(value: 'user', child: Text('Department user')),
              DropdownMenuItem(value: 'staff', child: Text('Staff')),
            ],
            onChanged: (v) => setState(() => role = v ?? 'user'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: nameC,
            decoration: const InputDecoration(labelText: 'Full name'),
          ),
          if (role == 'user') ...[
            const SizedBox(height: 10),
            deptDropdown(dept, (v) => setState(() => dept = v)),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: emailC,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: passC,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          if (error != null) ...[const SizedBox(height: 10), ErrorBox(error!)],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
        onPressed: saving ? null : save,
        child: const Text('Add'),
      ),
    ],
  );
}
