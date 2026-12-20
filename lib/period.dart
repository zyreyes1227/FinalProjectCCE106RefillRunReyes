import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'data.dart';
import 'widgets.dart';

/// Shared filter for a date range and optional time-of-day window.
class Period extends ChangeNotifier {
  String mode = 'Month';
  DateTime anchor = DateTime.now();
  int? fromMin, toMin;

  DateTime get start {
    switch (mode) {
      case 'Day':
        return DateTime(anchor.year, anchor.month, anchor.day);
      case 'Week':
        final d = DateTime(anchor.year, anchor.month, anchor.day);
        return d.subtract(Duration(days: d.weekday - 1));
      case 'Month':
        return DateTime(anchor.year, anchor.month);
      case 'Year':
        return DateTime(anchor.year);
      default:
        return DateTime(2000);
    }
  }

  DateTime get end {
    switch (mode) {
      case 'Day':
        return start.add(const Duration(days: 1));
      case 'Week':
        return start.add(const Duration(days: 7));
      case 'Month':
        return DateTime(anchor.year, anchor.month + 1);
      case 'Year':
        return DateTime(anchor.year + 1);
      default:
        return DateTime(3000);
    }
  }

  bool get hasTime => fromMin != null && toMin != null;

  bool has(DateTime d) {
    if (d.isBefore(start) || !d.isBefore(end)) return false;
    final from = fromMin, to = toMin;
    if (from == null || to == null) return true;
    final minute = d.hour * 60 + d.minute;
    return from <= to
        ? minute >= from && minute <= to
        : minute >= from || minute <= to;
  }

  String _clock(int minute) =>
      DateFormat('h:mm a')
          .format(DateTime(2000, 1, 1, minute ~/ 60, minute % 60));

  String get timeLabel =>
      hasTime ? '${_clock(fromMin!)} - ${_clock(toMin!)}' : 'Any time of day';

  String get label {
    switch (mode) {
      case 'Day':
        return DateFormat('EEE, MMM d, y').format(start);
      case 'Week':
        final last = end.subtract(const Duration(days: 1));
        return '${DateFormat('MMM d').format(start)} - ${DateFormat('MMM d, y').format(last)}';
      case 'Month':
        return DateFormat('MMMM y').format(start);
      case 'Year':
        return '${start.year}';
      default:
        return 'All time';
    }
  }

  String get fullLabel => hasTime ? '$label · $timeLabel' : label;

  void setMode(String m) {
    mode = m;
    notifyListeners();
  }

  void shift(int n) {
    switch (mode) {
      case 'Day':
        anchor = anchor.add(Duration(days: n));
        break;
      case 'Week':
        anchor = anchor.add(Duration(days: 7 * n));
        break;
      case 'Month':
        anchor = DateTime(anchor.year, anchor.month + n);
        break;
      case 'Year':
        anchor = DateTime(anchor.year + n, anchor.month);
        break;
    }
    notifyListeners();
  }

  void pick(DateTime date) {
    anchor = date;
    notifyListeners();
  }

  void today() {
    anchor = DateTime.now();
    notifyListeners();
  }

  void setTime(int from, int to) {
    fromMin = from;
    toMin = to;
    notifyListeners();
  }

  void clearTime() {
    fromMin = null;
    toMin = null;
    notifyListeners();
  }
}

List<Req> doneIn(List<Req> l, Period p) =>
    l.where((r) => r.status == 'Done' && p.has(r.doneAt)).toList();

class PeriodBar extends StatelessWidget {
  const PeriodBar({super.key});

  Future<void> pickDate(BuildContext context, Period period) async {
    final date = await showDatePicker(
      context: context,
      initialDate: period.anchor,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Choose a date',
    );
    if (date != null) period.pick(date);
  }

  Future<void> pickTime(BuildContext context, Period period) async {
    final from = await showTimePicker(
      context: context,
      initialTime: period.fromMin == null
          ? const TimeOfDay(hour: 8, minute: 0)
          : TimeOfDay(
              hour: period.fromMin! ~/ 60,
              minute: period.fromMin! % 60,
            ),
      helpText: 'FROM (start time)',
    );
    if (from == null || !context.mounted) return;
    final to = await showTimePicker(
      context: context,
      initialTime: period.toMin == null
          ? const TimeOfDay(hour: 17, minute: 0)
          : TimeOfDay(hour: period.toMin! ~/ 60, minute: period.toMin! % 60),
      helpText: 'TO (end time)',
    );
    if (to == null) return;
    period.setTime(from.hour * 60 + from.minute, to.hour * 60 + to.minute);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Period>();
    final isAll = p.mode == 'All';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['Day', 'Week', 'Month', 'Year', 'All']
                .map(
                  (mode) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(mode == 'All' ? 'All time' : mode),
                      selected: p.mode == mode,
                      onSelected: (_) => p.setMode(mode),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: context.appSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.appBorder),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: isAll ? null : () => p.shift(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: isAll ? null : () => pickDate(context, p),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!isAll)
                              const Padding(
                                padding: EdgeInsets.only(right: 6),
                                child: Icon(
                                  Icons.calendar_month,
                                  size: 18,
                                  color: kPrimary,
                                ),
                              ),
                            Flexible(
                              child: Text(
                                p.label,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (!isAll)
                          Text(
                            'Tap to choose a date',
                            style: TextStyle(
                              fontSize: 11,
                              color: context.appMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: isAll ? null : () => p.shift(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () => pickTime(context, p),
                icon: Icon(
                  Icons.schedule,
                  color: p.hasTime ? kPrimary : context.appMuted,
                ),
                label: Text(p.timeLabel),
              ),
            ),
            if (p.hasTime)
              IconButton(
                tooltip: 'Clear time',
                onPressed: p.clearTime,
                icon: const Icon(Icons.close),
              ),
            TextButton(onPressed: p.today, child: const Text('Today')),
          ],
        ),
      ],
    );
  }
}
