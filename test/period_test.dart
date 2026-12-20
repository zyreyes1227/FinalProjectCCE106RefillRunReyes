import 'package:flutter_test/flutter_test.dart';
import 'package:refillrun_mobile/charts.dart';
import 'package:refillrun_mobile/data.dart';
import 'package:refillrun_mobile/period.dart';

Req request({
  required String status,
  required DateTime createdAt,
  DateTime? completedAt,
}) => Req(
  id: 'request',
  uid: 'user',
  department: 'IT',
  room: '3B',
  note: '',
  status: status,
  floor: 3,
  total: 250,
  items: [],
  scheduled: createdAt,
  createdAt: createdAt,
  completedAt: completedAt,
);

void main() {
  test('roleFor recognizes staff email case-insensitively', () {
    expect(roleFor(' ZyraMayReyes12@gmail.com '), 'staff');
    expect(roleFor('z.reyes.556035@umindanao.edu.ph'), 'admin');
    expect(roleFor('employee@example.com'), 'user');
  });

  test('week period starts Monday and includes dates up to next Monday', () {
    final period = Period()
      ..mode = 'Week'
      ..anchor = DateTime(2026, 12, 2);

    expect(period.start, DateTime(2026, 11, 30));
    expect(period.end, DateTime(2026, 12, 7));
    expect(period.has(DateTime(2026, 12, 6, 23, 59)), isTrue);
    expect(period.has(DateTime(2026, 12, 7)), isFalse);
  });

  test('day period filters by date and selected time of day', () {
    final period = Period()
      ..mode = 'Day'
      ..anchor = DateTime(2026, 12, 14);
    period.setTime(8 * 60, 12 * 60);

    expect(period.start, DateTime(2026, 12, 14));
    expect(period.end, DateTime(2026, 12, 15));
    expect(period.has(DateTime(2026, 12, 14, 8)), isTrue);
    expect(period.has(DateTime(2026, 12, 14, 12)), isTrue);
    expect(period.has(DateTime(2026, 12, 14, 12, 1)), isFalse);
    expect(period.has(DateTime(2026, 12, 13, 9)), isFalse);
    expect(period.fullLabel, contains('8:00 AM - 12:00 PM'));
  });

  test('day revenue trend has one bar per hour for the selected date', () {
    final period = Period()
      ..mode = 'Day'
      ..anchor = DateTime(2026, 12, 14);
    final requests = [
      request(
        status: 'Done',
        createdAt: DateTime(2026, 12, 14, 8),
        completedAt: DateTime(2026, 12, 14, 8, 30),
      ),
      request(
        status: 'Done',
        createdAt: DateTime(2026, 12, 15, 8),
        completedAt: DateTime(2026, 12, 15, 8, 30),
      ),
    ];

    final trend = buildTrend(period, requests);

    expect(trend, hasLength(24));
    expect(trend.first.label, '12a');
    expect(trend[8].label, '8a');
    expect(trend[8].value, 250);
    expect(trend.last.label, '11p');
  });

  test('completed billing period uses completion date, not request date', () {
    final period = Period()
      ..mode = 'Month'
      ..anchor = DateTime(2026, 12, 2);
    final requests = [
      request(
        status: 'Done',
        createdAt: DateTime(2026, 11, 30),
        completedAt: DateTime(2026, 12, 1),
      ),
      request(
        status: 'Done',
        createdAt: DateTime(2026, 12, 1),
        completedAt: DateTime(2026, 11, 30),
      ),
      request(status: 'Received', createdAt: DateTime(2026, 12, 1)),
    ];

    expect(doneIn(requests, period).map((r) => r.createdAt).toList(), [
      DateTime(2026, 11, 30),
    ]);
  });
}
