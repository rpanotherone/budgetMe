import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Injectable "now". Override in tests:
/// `clockProvider.overrideWithValue(() => DateTime(2026, 1, 5, 9))`.
typedef Clock = DateTime Function();

final Provider<Clock> clockProvider = Provider<Clock>((ref) => DateTime.now);

/// Greeting for the local hour: 05-11 morning, 12-16 afternoon, 17-20 evening, otherwise night.
String greetingFor(DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 12) return 'Good morning';
  if (h >= 12 && h < 17) return 'Good afternoon';
  if (h >= 17 && h < 21) return 'Good evening';
  return 'Good night';
}

/// "May 2026".
String monthYear(DateTime d) => DateFormat('MMMM yyyy').format(d);

/// "28 May 2026".
String dayMonthYear(DateTime d) => DateFormat('d MMM yyyy').format(d);

/// "Today", "Yesterday" or "28 May 2026" relative to [now] (calendar days, not 24h blocks).
String relativeDayLabel(DateTime date, DateTime now) {
  final a = DateTime(date.year, date.month, date.day);
  final b = DateTime(now.year, now.month, now.day);
  final diff = b.difference(a).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return dayMonthYear(date);
}

/// "7:30 PM".
String timeOfDayLabel(DateTime d) => DateFormat('h:mm a').format(d);
