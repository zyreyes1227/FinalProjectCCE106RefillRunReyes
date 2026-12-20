import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'data.dart';
import 'period.dart';
import 'widgets.dart';

class StaffNav extends ChangeNotifier {
  int tab = 0;
  String? selected;
  void go(int i) {
    tab = i;
    notifyListeners();
  }

  void open(String id) {
    selected = id;
    tab = 1;
    notifyListeners();
  }
}

class StaffShell extends StatelessWidget {
  const StaffShell({super.key});
  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => StaffNav()),
      ChangeNotifierProvider(create: (_) => Period()),
    ],
    child: const _StaffBody(),
  );
}

class _StaffBody extends StatefulWidget {
  const _StaffBody();
  @override
  State<_StaffBody> createState() => _StaffBodyState();
}

class _StaffBodyState extends State<_StaffBody> {
  StreamSubscription? sub;
  final seen = <String>{};

  @override
  void initState() {
    super.initState();
    final s = context.read<AppState>();
    sub = s.allRequests().listen((list) {
      for (final r in list) {
        if (seen.add(r.id)) {
          final fresh = DateTime.now().difference(r.createdAt).inMinutes < 2;
          if (fresh && r.status == 'Received' && s.notify && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(
                  'New request: ${r.summary} · ${r.department}, Floor ${r.floor}',
                ),
              ),
            );
          }
        }
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<StaffNav>();
    const pages = [
      StaffJobsPage(),
      StaffDetailsPage(),
      StaffHistoryPage(),
      StaffProfilePage(),
    ];
    return Scaffold(
      body: pages[nav.tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: nav.tab,
        onDestinationSelected: nav.go,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Jobs',
          ),
          NavigationDestination(
            icon: Icon(Icons.info_outline),
            selectedIcon: Icon(Icons.info),
            label: 'Details',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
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

// ---------------- 1. Jobs ----------------
class StaffJobsPage extends StatefulWidget {
  const StaffJobsPage({super.key});
  @override
  State<StaffJobsPage> createState() => _StaffJobsPageState();
}

class _StaffJobsPageState extends State<StaffJobsPage> {
  String range = 'Week';
  int? floor;
  String status = 'All';

  bool inRange(DateTime d) {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    switch (range) {
      case 'Today':
        return d.year == n.year && d.month == n.month && d.day == n.day;
      case 'Week':
        final start = today.subtract(Duration(days: today.weekday - 1));
        return !d.isBefore(start) &&
            d.isBefore(start.add(const Duration(days: 7)));
      default:
        return d.year == n.year && d.month == n.month;
    }
  }

  Widget chips(List<String> items, String value, ValueChanged<String> on) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: items
              .map(
                (f) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: value == f,
                    onSelected: (_) => on(f),
                  ),
                ),
              )
              .toList(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return StreamBuilder<List<Req>>(
      stream: s.allRequests(),
      builder: (c, snap) {
        final all = snap.data ?? [];
        final floors = all.map((r) => r.floor).toSet().toList()..sort();
        final list =
            all
                .where(
                  (r) =>
                      inRange(r.scheduled) &&
                      (floor == null || r.floor == floor) &&
                      (status == 'All' || r.status == status),
                )
                .toList()
              ..sort((a, b) => a.scheduled.compareTo(b.scheduled));
        return PageList(
          small: 'BlueDrop staff',
          title: 'Jobs',
          children: [
            chips(
              ['Today', 'Week', 'Month'],
              range,
              (v) => setState(() => range = v),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int?>(
              initialValue: floors.contains(floor) ? floor : null,
              decoration: const InputDecoration(labelText: 'Floor'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('All floors'),
                ),
                ...floors.map(
                  (f) =>
                      DropdownMenuItem<int?>(value: f, child: Text('Floor $f')),
                ),
              ],
              onChanged: (v) => setState(() => floor = v),
            ),
            const SizedBox(height: 10),
            chips(
              ['All', 'Received', 'On the way', 'Done'],
              status,
              (v) => setState(() => status = v),
            ),
            const SizedBox(height: 14),
            Text(
              '${list.length} job${list.length == 1 ? '' : 's'}',
              style: TextStyle(color: context.appMuted),
            ),
            const SizedBox(height: 8),
            if (list.isEmpty)
              const Empty(Icons.assignment_outlined, 'No jobs here'),
            ...list.map(
              (r) => ReqCard(
                r,
                showDept: true,
                showPrice: false,
                action: staffAction(c, r),
                onTap: () => c.read<StaffNav>().open(r.id),
              ),
            ),
          ],
        );
      },
    );
  }
}

Widget? staffAction(BuildContext context, Req request) {
  if (request.status == 'Done') return null;
  final style = FilledButton.styleFrom(
    minimumSize: const Size(0, 44),
    padding: const EdgeInsets.symmetric(horizontal: 16),
  );
  if (request.status == 'Received') {
    return FilledButton(
      style: style,
      onPressed: () async {
        try {
          await context.read<AppState>().setStatus(request.id, 'On the way');
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(errMsg(e))));
          }
        }
      },
      child: const Text('Mark on the way'),
    );
  }
  return FilledButton.icon(
    style: style,
    onPressed: () => context.read<StaffNav>().open(request.id),
    icon: const Icon(Icons.photo_camera_outlined),
    label: const Text('Add proof'),
  );
}

// ---------------- 2. Job details ----------------
class StaffDetailsPage extends StatefulWidget {
  const StaffDetailsPage({super.key});

  @override
  State<StaffDetailsPage> createState() => _StaffDetailsPageState();
}

class _StaffDetailsPageState extends State<StaffDetailsPage> {
  Uint8List? photo;
  String? photoFor;
  bool busy = false;
  final picker = ImagePicker();

  void snack(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
  );

  Future<void> take(ImageSource source, String jobId) async {
    try {
      final selected = await picker.pickImage(
        source: source,
        maxWidth: 900,
        maxHeight: 900,
        imageQuality: 60,
      );
      if (selected == null) return;
      final bytes = await selected.readAsBytes();
      if (!mounted) return;
      setState(() {
        photo = bytes;
        photoFor = jobId;
      });
    } catch (e) {
      if (mounted) snack(errMsg(e));
    }
  }

  Future<void> finish(Req job) async {
    setState(() => busy = true);
    try {
      await context.read<AppState>().completeWithProof(job.id, photo!);
      if (mounted) {
        setState(() {
          photo = null;
          photoFor = null;
        });
      }
    } catch (e) {
      if (mounted) snack(errMsg(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget info(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: kPrimary, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: context.appMuted),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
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
    final nav = context.watch<StaffNav>();
    return StreamBuilder<List<Req>>(
      stream: s.allRequests(),
      builder: (c, snap) {
        final all = snap.data ?? [];
        Req? r;
        for (final x in all) {
          if (x.id == nav.selected) r = x;
        }
        final isNext = r == null;
        if (r == null) {
          final pending = all.where((x) => x.status != 'Done').toList()
            ..sort((a, b) => a.scheduled.compareTo(b.scheduled));
          if (pending.isNotEmpty) r = pending.first;
        }
        if (r == null) {
          return PageList(
            small: 'Job',
            title: 'Details',
            children: const [Empty(Icons.task_alt, 'No jobs to show')],
          );
        }
        final job = r;
        final hasPhoto = photo != null && photoFor == job.id;
        return PageList(
          small: isNext ? 'Next job' : 'Job',
          title: 'Details',
          children: [
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          job.department,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      StatusChip(job.status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  info(
                    context,
                    Icons.apartment,
                    'Location',
                    'Floor ${job.floor}, Room ${job.room}',
                  ),
                  info(context, Icons.event, 'Scheduled', when(job.scheduled)),
                  const Divider(height: 24),
                  Text(
                    'Services',
                    style: TextStyle(fontSize: 12, color: context.appMuted),
                  ),
                  const SizedBox(height: 6),
                  ...job.items.map(
                    (i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline,
                            color: kPrimary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              i.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            'x ${i.qty}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (job.note.isNotEmpty) ...[
                    const Divider(height: 24),
                    info(context, Icons.notes, 'Note', job.note),
                  ],
                  const SizedBox(height: 16),
                  StepsRow(job.status),
                ],
              ),
            ),
            if (job.status == 'Received')
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(64),
                ),
                onPressed: () async {
                  try {
                    await context.read<AppState>().setStatus(
                      job.id,
                      'On the way',
                    );
                  } catch (e) {
                    if (c.mounted) snack(errMsg(e));
                  }
                },
                child: const Text(
                  'Mark on the way',
                  style: TextStyle(fontSize: 18),
                ),
              ),
            if (job.status == 'On the way') ...[
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Proof of delivery',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Take or upload a photo to finish this job.',
                      style: TextStyle(color: context.appMuted),
                    ),
                    const SizedBox(height: 12),
                    if (hasPhoto)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          photo!,
                          height: 220,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Container(
                        height: 120,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: context.appPrimaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo_outlined,
                              size: 36,
                              color: context.appMuted,
                            ),
                            SizedBox(height: 6),
                            Text(
                              'No photo yet',
                              style: TextStyle(color: context.appMuted),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: busy
                                ? null
                                : () => take(ImageSource.camera, job.id),
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: Text(hasPhoto ? 'Retake' : 'Take photo'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: busy
                                ? null
                                : () => take(ImageSource.gallery, job.id),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Upload'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(64),
                  backgroundColor: kGreen,
                ),
                onPressed: hasPhoto && !busy ? () => finish(job) : null,
                child: busy
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        hasPhoto ? 'Mark done' : 'Add a photo to finish',
                        style: const TextStyle(fontSize: 18),
                      ),
              ),
            ],
            if (job.status == 'Done') ...[
              Panel(
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: kGreen),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Done · ${when(job.doneAt)}',
                        style: const TextStyle(
                          color: kGreen,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (job.hasProof)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Proof of delivery',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ProofImage(job.id),
                    ],
                  ),
                ),
              if (job.rating != null)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Customer rating',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Stars(job.rating!, size: 26),
                      if (job.feedback.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          '"${job.feedback}"',
                          style: const TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => context.read<StaffNav>().go(0),
              child: const Text('Back to jobs'),
            ),
          ],
        );
      },
    );
  }
}

// ---------------- 3. History ----------------
class StaffHistoryPage extends StatelessWidget {
  const StaffHistoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final per = context.watch<Period>();
    return StreamBuilder<List<Req>>(
      stream: s.allRequests(),
      builder: (c, snap) {
        final done = doneIn(snap.data ?? [], per)
          ..sort((a, b) => b.doneAt.compareTo(a.doneAt));
        return PageList(
          small: 'Finished work',
          title: 'History',
          children: [
            const PeriodBar(),
            const SizedBox(height: 14),
            Text(
              '${done.length} completed job${done.length == 1 ? '' : 's'}',
              style: TextStyle(color: context.appMuted),
            ),
            const SizedBox(height: 8),
            if (done.isEmpty)
              const Empty(Icons.history, 'Nothing completed in this period'),
            ...done.map(
              (r) => ReqCard(
                r,
                showDept: true,
                showPrice: false,
                onTap: () => c.read<StaffNav>().open(r.id),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------- 4. Profile ----------------
class StaffProfilePage extends StatelessWidget {
  final bool showPageHeader;
  const StaffProfilePage({super.key, this.showPageHeader = true});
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
                      'BlueDrop Water Station staff',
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
              'New request alerts',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text('Tell me when a new request comes in'),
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

class StaffProfileRoute extends StatelessWidget {
  const StaffProfileRoute({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: const StaffProfilePage(showPageHeader: false),
  );
}
