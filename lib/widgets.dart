import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'appearance.dart';
import 'data.dart';

// ---- Colors (simple palette) ----
const kPrimary = Color(0xFF0B6BCB); // main blue: buttons, active items
const kBg = Color(0xFFF4F7FB); // page background
const kGreen = Color(0xFF15803D); // Done
const kAmber = Color(0xFFB45309); // Received / waiting
const kRed = Color(0xFFB91C1C); // errors

extension AppThemeColors on BuildContext {
  Color get appText => Theme.of(this).colorScheme.onSurface;
  Color get appMuted => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get appBorder => Theme.of(this).colorScheme.outlineVariant;
  Color get appSurface => Theme.of(this).colorScheme.surface;
  Color get appPrimaryContainer => Theme.of(this).colorScheme.primaryContainer;
}

String peso(num n) => '₱${NumberFormat('#,##0').format(n)}';
String when(DateTime d) => DateFormat('MMM d, h:mm a').format(d);

IconData iconFor(String k) {
  switch (k) {
    case 'drop':
      return Icons.water_drop_outlined;
    case 'container':
      return Icons.inventory_2_outlined;
    case 'wrench':
      return Icons.build_outlined;
    case 'clean':
      return Icons.cleaning_services_outlined;
    case 'filter':
      return Icons.filter_alt_outlined;
    case 'tools':
      return Icons.handyman_outlined;
    case 'plumbing':
      return Icons.plumbing;
    case 'drain':
      return Icons.water_damage_outlined;
    case 'tank':
      return Icons.opacity;
    default:
      return Icons.search;
  }
}

const serviceIcons = {
  'drop': 'Water drop',
  'container': 'Gallon container',
  'wrench': 'Wrench',
  'clean': 'Cleaning',
  'filter': 'Filter',
  'tools': 'Tools',
  'plumbing': 'Plumbing',
  'drain': 'Drain',
  'tank': 'Tank',
  'search': 'Inspection',
};

Color statusColor(String s) =>
    s == 'Done' ? kGreen : (s == 'On the way' ? kPrimary : kAmber);

class Panel extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Panel({super.key, required this.child, this.onTap});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: context.appSurface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: context.appBorder),
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

class Empty extends StatelessWidget {
  final IconData icon;
  final String text;
  const Empty(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36),
    child: Column(
      children: [
        Icon(icon, size: 44, color: context.appMuted),
        const SizedBox(height: 8),
        Text(text, style: TextStyle(color: context.appMuted, fontSize: 15)),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final int? step;
  const SectionTitle(this.text, {super.key, this.step});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Row(
      children: [
        if (step != null)
          Container(
            width: 26,
            height: 26,
            margin: const EdgeInsets.only(right: 10),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: kPrimary,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$step',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        Text(
          text,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
}

class ErrorBox extends StatelessWidget {
  final String msg;
  const ErrorBox(this.msg, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFEE2E2),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.error_outline, color: kRed),
        const SizedBox(width: 8),
        Expanded(
          child: Text(msg, style: const TextStyle(color: kRed)),
        ),
      ],
    ),
  );
}

class GradCard extends StatelessWidget {
  final String label, amount, sub;
  const GradCard({
    super.key,
    required this.label,
    required this.amount,
    this.sub = '',
  });
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: kPrimary,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 14)),
        const SizedBox(height: 4),
        Text(
          amount,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 36,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (sub.isNotEmpty)
          Text(
            sub,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
      ],
    ),
  );
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    final icon = status == 'Done'
        ? Icons.check_circle_outline
        : (status == 'On the way'
              ? Icons.local_shipping_outlined
              : Icons.schedule);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 4),
          Text(
            status,
            style: TextStyle(
              color: c,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class StepsRow extends StatelessWidget {
  final String status;
  const StepsRow(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    const steps = ['Received', 'On the way', 'Done'];
    final idx = steps.indexOf(status);
    return Row(
      children: [
        for (var i = 0; i < 3; i++)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 6,
                  margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
                  decoration: BoxDecoration(
                    color: i <= idx ? statusColor(status) : context.appBorder,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  steps[i],
                  style: TextStyle(
                    fontSize: 11,
                    color: i <= idx ? context.appText : context.appMuted,
                    fontWeight: i == idx ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

const kStar = Color(0xFFF59E0B);

class Stars extends StatelessWidget {
  final int value;
  final double size;
  const Stars(this.value, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          i <= value ? Icons.star : Icons.star_border,
          color: kStar,
          size: size,
        ),
    ],
  );
}

class AppearanceButton extends StatelessWidget {
  const AppearanceButton({super.key});

  Future<void> _choose(BuildContext context) async {
    final appearance = context.read<Appearance>();
    final mode = await showDialog<ThemeMode>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Appearance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _option(
              dialogContext,
              appearance,
              ThemeMode.system,
              'System default',
              Icons.brightness_auto_outlined,
            ),
            _option(
              dialogContext,
              appearance,
              ThemeMode.light,
              'Light',
              Icons.light_mode_outlined,
            ),
            _option(
              dialogContext,
              appearance,
              ThemeMode.dark,
              'Dark',
              Icons.dark_mode_outlined,
            ),
          ],
        ),
      ),
    );
    if (mode == null) return;

    try {
      await appearance.setThemeMode(mode);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errMsg(e))));
      }
    }
  }

  Widget _option(
    BuildContext context,
    Appearance appearance,
    ThemeMode mode,
    String label,
    IconData icon,
  ) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(label),
    trailing: Icon(
      appearance.themeMode == mode
          ? Icons.radio_button_checked
          : Icons.radio_button_unchecked,
    ),
    onTap: () => Navigator.pop(context, mode),
  );

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<Appearance>();
    return Panel(
      onTap: () => _choose(context),
      child: Row(
        children: [
          const Icon(Icons.palette_outlined, color: kPrimary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Appearance',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  appearance.themeModeLabel,
                  style: TextStyle(color: context.appMuted),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: context.appMuted),
        ],
      ),
    );
  }
}

class ProofImage extends StatefulWidget {
  final String reqId;
  const ProofImage(this.reqId, {super.key});

  @override
  State<ProofImage> createState() => _ProofImageState();
}

class _ProofImageState extends State<ProofImage> {
  late final Future<String?> image = context.read<AppState>().proofImage(
    widget.reqId,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: image,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox(
          height: 160,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError) {
        return Text('Could not load proof: ${errMsg(snapshot.error!)}');
      }
      final url = snapshot.data;
      if (url == null) {
        return const SizedBox(
          height: 100,
          child: Center(child: Text('No photo found.')),
        );
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: Image.network(
            url,
            fit: BoxFit.contain,
            width: double.infinity,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const SizedBox(
                    height: 160,
                    child: Center(child: CircularProgressIndicator()),
                  ),
            errorBuilder: (context, error, stackTrace) => const SizedBox(
              height: 100,
              child: Center(child: Text('Could not load the proof photo.')),
            ),
          ),
        ),
      );
    },
  );
}

void showProof(BuildContext context, Req request) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Proof of delivery'),
    content: SizedBox(width: 320, child: ProofImage(request.id)),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
    ],
  ),
);

class ReqCard extends StatelessWidget {
  final Req r;
  final bool showDept, showPrice;
  final Widget? action;
  final VoidCallback? onTap;
  const ReqCard(
    this.r, {
    super.key,
    this.showDept = false,
    this.showPrice = true,
    this.action,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                r.summary,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 8),
            StatusChip(r.status),
          ],
        ),
        const SizedBox(height: 6),
        if (showDept)
          Text(
            r.department,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: kPrimary,
            ),
          ),
        Text(
          'Floor ${r.floor}, Room ${r.room}',
          style: TextStyle(color: context.appMuted),
        ),
        Text(when(r.scheduled), style: TextStyle(color: context.appMuted)),
        if (r.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Note: ${r.note}'),
          ),
        const SizedBox(height: 12),
        StepsRow(r.status),
        if (r.status == 'Done' && r.hasProof)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: TextButton.icon(
              onPressed: () => showProof(context, r),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('View proof photo'),
            ),
          ),
        if (r.rating != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stars(r.rating!),
                if (r.feedback.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '"${r.feedback}"',
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ),
              ],
            ),
          ),
        if (showPrice || action != null) const SizedBox(height: 12),
        if (showPrice || action != null)
          Row(
            children: [
              if (showPrice)
                Text(
                  peso(r.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              const Spacer(),
              ?action,
            ],
          ),
      ],
    ),
  );
}

class PageList extends StatelessWidget {
  final String small, title;
  final List<Widget> children;
  final bool showHeader, showAccountAction;
  const PageList({
    super.key,
    required this.small,
    required this.title,
    required this.children,
    this.showHeader = true,
    this.showAccountAction = true,
  });
  @override
  Widget build(BuildContext context) {
    final name = context.watch<AppState>().profile?.name ?? '?';
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          if (showHeader)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        small,
                        style: TextStyle(color: context.appMuted, fontSize: 14),
                      ),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showAccountAction)
                  IconButton(
                    tooltip: 'Profile',
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/profile'),
                    icon: CircleAvatar(
                      radius: 22,
                      backgroundColor: kPrimary,
                      child: Text(
                        name.isEmpty ? '?' : name[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          if (showHeader) const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }
}

Widget deptDropdown(String value, ValueChanged<String> onChanged) =>
    DropdownButtonFormField<String>(
      initialValue: value,
      decoration: const InputDecoration(labelText: 'Department'),
      items: departments
          .map((d) => DropdownMenuItem(value: d, child: Text(d)))
          .toList(),
      onChanged: (v) => onChanged(v ?? value),
    );
