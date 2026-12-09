/// How often a recurring rule repeats.
enum Frequency {
  daily,
  weekly,
  monthly,
  yearly;

  String get wire => name.toUpperCase();

  String get label => switch (this) {
        Frequency.daily => 'Every day',
        Frequency.weekly => 'Every week',
        Frequency.monthly => 'Every month',
        Frequency.yearly => 'Every year',
      };

  static Frequency parse(String raw) => Frequency.values.firstWhere(
        (f) => f.wire == raw.trim().toUpperCase(),
        orElse: () => throw ArgumentError('Unknown frequency: $raw'),
      );
}

/// Calendar day without a time zone, formatted `YYYY-MM-DD`.
String dayText(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime utcDay(String s) {
  final p = s.split('-');
  return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

int _daysIn(int year, int month) => DateTime.utc(year, month + 1, 0).day;

/// The [n]th occurrence (0 is [start]). Months and years keep the START day and fall back to the last day of a
/// shorter month, so a rule starting on the 31st runs on 28/29, 30 and 31 and never drifts. The server uses the same
/// rule (`RecurrenceTest` on both sides share the same table of expected dates).
DateTime occurrence(DateTime start, Frequency f, int n) {
  final s = DateTime.utc(start.year, start.month, start.day);
  switch (f) {
    case Frequency.daily:
      return s.add(Duration(days: n));
    case Frequency.weekly:
      return s.add(Duration(days: 7 * n));
    case Frequency.monthly:
      final total = s.month - 1 + n;
      final y = s.year + total ~/ 12;
      final m = total % 12 + 1;
      final d = s.day < _daysIn(y, m) ? s.day : _daysIn(y, m);
      return DateTime.utc(y, m, d);
    case Frequency.yearly:
      final y = s.year + n;
      final d = s.day < _daysIn(y, s.month) ? s.day : _daysIn(y, s.month);
      return DateTime.utc(y, s.month, d);
  }
}

/// Most occurrences created for one rule in one run (a rule left alone for years catches up over several runs).
const int maxCatchUp = 500;

/// Occurrences due on or before [today], after [lastCreated] (null = none yet), not after [end]; oldest first.
List<DateTime> dueOccurrences({
  required DateTime start,
  required Frequency frequency,
  required DateTime today,
  DateTime? lastCreated,
  DateTime? end,
}) {
  final limit = DateTime.utc(today.year, today.month, today.day);
  final out = <DateTime>[];
  for (var n = 0; out.length < maxCatchUp; n++) {
    final d = occurrence(start, frequency, n);
    if (d.isAfter(limit)) break;
    if (end != null && d.isAfter(end)) break;
    if (lastCreated != null && !d.isAfter(lastCreated)) continue;
    out.add(d);
  }
  return out;
}

/// The next occurrence after [after] (for the "Next" line), or null when the rule has ended.
DateTime? nextOccurrence({
  required DateTime start,
  required Frequency frequency,
  required DateTime after,
  DateTime? end,
}) {
  final a = DateTime.utc(after.year, after.month, after.day);
  for (var n = 0; n < 100000; n++) {
    final d = occurrence(start, frequency, n);
    if (end != null && d.isAfter(end)) return null;
    if (d.isAfter(a)) return d;
  }
  return null;
}
