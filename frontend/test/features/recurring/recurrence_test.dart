import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart';

List<String> days(List<DateTime> l) => l.map(dayText).toList();

void main() {
  test('monthly on the 31st keeps its day and clamps in short months', () {
    final s = DateTime.utc(2026, 1, 31);
    final got = days([for (var n = 0; n < 5; n++) occurrence(s, Frequency.monthly, n)]);
    expect(got, ['2026-01-31', '2026-02-28', '2026-03-31', '2026-04-30', '2026-05-31']);
  });

  test('monthly crosses the year and a leap February', () {
    final s = DateTime.utc(2027, 11, 30);
    expect(days([for (var n = 0; n < 5; n++) occurrence(s, Frequency.monthly, n)]),
        ['2027-11-30', '2027-12-30', '2028-01-30', '2028-02-29', '2028-03-30']);
  });

  test('yearly on 29 Feb', () {
    final s = DateTime.utc(2024, 2, 29);
    expect(days([for (var n = 0; n < 3; n++) occurrence(s, Frequency.yearly, n)]),
        ['2024-02-29', '2025-02-28', '2026-02-28']);
  });

  test('weekly and daily', () {
    final s = DateTime.utc(2026, 12, 28);
    expect(dayText(occurrence(s, Frequency.weekly, 1)), '2027-01-04');
    expect(dayText(occurrence(s, Frequency.daily, 5)), '2027-01-02');
  });

  test('catch-up creates every missed day once and nothing the second time', () {
    final s = DateTime.utc(2026, 1, 31);
    final first = dueOccurrences(start: s, frequency: Frequency.monthly, today: DateTime(2026, 4, 30));
    expect(days(first), ['2026-01-31', '2026-02-28', '2026-03-31', '2026-04-30']);
    final again = dueOccurrences(
        start: s, frequency: Frequency.monthly, today: DateTime(2026, 4, 30), lastCreated: first.last);
    expect(again, isEmpty);
    final later = dueOccurrences(
        start: s, frequency: Frequency.monthly, today: DateTime(2026, 5, 31), lastCreated: first.last);
    expect(days(later), ['2026-05-31']);
  });

  test('future start creates nothing, end date stops the rule', () {
    expect(dueOccurrences(start: DateTime.utc(2027, 1, 1), frequency: Frequency.daily, today: DateTime(2026, 12, 1)),
        isEmpty);
    final ended = dueOccurrences(
        start: DateTime.utc(2026, 1, 1),
        frequency: Frequency.monthly,
        today: DateTime(2026, 12, 1),
        end: DateTime.utc(2026, 3, 1));
    expect(days(ended), ['2026-01-01', '2026-02-01', '2026-03-01']);
    expect(
        nextOccurrence(
            start: DateTime.utc(2026, 1, 1), frequency: Frequency.monthly, after: DateTime(2026, 3, 1), end: DateTime.utc(2026, 3, 1)),
        isNull);
  });

  test('catch-up is capped per run', () {
    final got = dueOccurrences(start: DateTime.utc(2020, 1, 1), frequency: Frequency.daily, today: DateTime(2026, 1, 1));
    expect(got.length, maxCatchUp);
  });
}
