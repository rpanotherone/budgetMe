import 'package:spenticals/core/time/clock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('greetingFor', () {
    String at(int h, [int m = 0]) => greetingFor(DateTime(2026, 6, 1, h, m));

    test('morning 05:00-11:59', () {
      expect(at(5), 'Good morning');
      expect(at(11, 59), 'Good morning');
    });
    test('afternoon 12:00-16:59', () {
      expect(at(12), 'Good afternoon');
      expect(at(16, 59), 'Good afternoon');
    });
    test('evening 17:00-04:59', () {
      expect(at(17), 'Good evening');
      expect(at(23, 59), 'Good evening');
      expect(at(0), 'Good evening');
      expect(at(4, 59), 'Good evening');
    });
  });

  group('date labels', () {
    final now = DateTime(2026, 3, 15, 10, 30);

    test('relativeDayLabel uses calendar days', () {
      expect(relativeDayLabel(DateTime(2026, 3, 15, 0, 1), now), 'Today');
      expect(relativeDayLabel(DateTime(2026, 3, 14, 23, 59), now), 'Yesterday');
      expect(relativeDayLabel(DateTime(2026, 3, 1), now), '1 Mar 2026');
      expect(relativeDayLabel(DateTime(2025, 12, 31), now), '31 Dec 2025');
    });

    test('month and time formats', () {
      expect(monthYear(now), 'March 2026');
      expect(dayMonthYear(now), '15 Mar 2026');
      expect(timeOfDayLabel(DateTime(2026, 3, 15, 19, 30)), '7:30 PM');
      expect(timeOfDayLabel(DateTime(2026, 3, 15, 0, 5)), '12:05 AM');
    });

    test('month rolls over at year boundaries', () {
      expect(monthYear(DateTime(2027, 1, 1)), 'January 2027');
    });
  });
}
