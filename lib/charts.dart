import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'period.dart';
import 'widgets.dart';

class Trend {
  final String label;
  final double value;
  Trend(this.label, this.value);
}

/// Revenue grouped by day (week/month), month (year), or year (all time).
List<Trend> buildTrend(Period p, List<Req> done) {
  double sum(bool Function(DateTime) f) =>
      done.where((r) => f(r.doneAt)).fold(0.0, (a, r) => a + r.total);
  final out = <Trend>[];
  switch (p.mode) {
    case 'Day':
      final day = p.start;
      for (var hour = 0; hour < 24; hour++) {
        final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
        out.add(
          Trend(
            '$displayHour${hour < 12 ? 'a' : 'p'}',
            sum(
              (time) =>
                  time.year == day.year &&
                  time.month == day.month &&
                  time.day == day.day &&
                  time.hour == hour,
            ),
          ),
        );
      }
      break;
    case 'Week':
      for (var i = 0; i < 7; i++) {
        final d = p.start.add(Duration(days: i));
        out.add(
          Trend(
            DateFormat('E').format(d),
            sum(
              (x) => x.year == d.year && x.month == d.month && x.day == d.day,
            ),
          ),
        );
      }
      break;
    case 'Month':
      final days = DateTime(p.start.year, p.start.month + 1, 0).day;
      for (var d = 1; d <= days; d++) {
        out.add(Trend('$d', sum((x) => x.day == d)));
      }
      break;
    case 'Year':
      for (var m = 1; m <= 12; m++) {
        out.add(
          Trend(
            DateFormat('MMM').format(DateTime(p.start.year, m)),
            sum((x) => x.month == m),
          ),
        );
      }
      break;
    default:
      final years = done.map((r) => r.doneAt.year).toSet().toList()..sort();
      for (final y in years) {
        out.add(Trend('$y', sum((x) => x.year == y)));
      }
  }
  return out;
}

class ChartPanel extends StatelessWidget {
  final String title, subtitle;
  final Widget child;
  const ChartPanel({
    super.key,
    required this.title,
    this.subtitle = '',
    required this.child,
  });
  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            style: TextStyle(color: context.appMuted, fontSize: 12),
          ),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

class RevenueChart extends StatelessWidget {
  final List<Trend> data;
  const RevenueChart(this.data, {super.key});
  @override
  Widget build(BuildContext context) {
    final maxV = data.fold<double>(0, (m, e) => e.value > m ? e.value : m);
    if (maxV == 0) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'No completed requests in this period',
            style: TextStyle(color: context.appMuted),
          ),
        ),
      );
    }
    final step = data.length > 12 ? 5 : 1;
    const hidden = AxisTitles(sideTitles: SideTitles(showTitles: false));
    return SizedBox(
      height: 210,
      child: BarChart(
        BarChartData(
          maxY: maxV * 1.2,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxV * 1.2 / 4,
            getDrawingHorizontalLine: (v) =>
                FlLine(color: context.appBorder, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: hidden,
            rightTitles: hidden,
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: maxV * 1.2 / 4,
                getTitlesWidget: (v, m) => Text(
                  NumberFormat.compact().format(v),
                  style: TextStyle(fontSize: 10, color: context.appMuted),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (v, m) {
                  final i = v.toInt();
                  if (i < 0 || i >= data.length || i % step != 0) {
                    return const SizedBox();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      data[i].label,
                      style: TextStyle(fontSize: 10, color: context.appMuted),
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                '${data[gi].label}\n${peso(rod.toY)}',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < data.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: data[i].value,
                    color: kPrimary,
                    width: data.length > 12 ? 6 : (data.length > 7 ? 14 : 20),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class StatusDonut extends StatelessWidget {
  final int received, onTheWay, done;
  const StatusDonut(this.received, this.onTheWay, this.done, {super.key});
  @override
  Widget build(BuildContext context) {
    final total = received + onTheWay + done;
    if (total == 0) {
      return SizedBox(
        height: 100,
        child: Center(
          child: Text(
            'No requests in this period',
            style: TextStyle(color: context.appMuted),
          ),
        ),
      );
    }
    PieChartSectionData sec(int v, Color c) => PieChartSectionData(
      value: v.toDouble(),
      color: c,
      radius: 28,
      title: v == 0 ? '' : '$v',
      titleStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.bold,
        fontSize: 13,
      ),
    );
    Widget legend(String t, int v, Color c) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(t)),
          Text('$v', style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
    return Row(
      children: [
        SizedBox(
          width: 140,
          height: 140,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 38,
              sections: [
                sec(received, kAmber),
                sec(onTheWay, kPrimary),
                sec(done, kGreen),
              ],
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            children: [
              legend('Received', received, kAmber),
              legend('On the way', onTheWay, kPrimary),
              legend('Done', done, kGreen),
            ],
          ),
        ),
      ],
    );
  }
}

class HBars extends StatelessWidget {
  final List<MapEntry<String, num>> items;
  final bool money;
  const HBars(this.items, {super.key, this.money = true});
  @override
  Widget build(BuildContext context) {
    final maxV = items.fold<num>(0, (m, e) => e.value > m ? e.value : m);
    if (items.isEmpty || maxV == 0) {
      return SizedBox(
        height: 80,
        child: Center(
          child: Text(
            'Nothing to show yet',
            style: TextStyle(color: context.appMuted),
          ),
        ),
      );
    }
    return Column(
      children: items
          .map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.key,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        money ? peso(e.value) : '${e.value}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: e.value / maxV,
                      minHeight: 8,
                      backgroundColor: context.appPrimaryContainer,
                      color: kPrimary,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
