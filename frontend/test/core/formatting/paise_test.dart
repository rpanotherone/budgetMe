import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Decimal-safe money for plans: integer paise, never double arithmetic for totals.
void main() {
  group('parsePaise', () {
    test('exact decimals', () {
      expect(parsePaise('0'), 0);
      expect(parsePaise('680'), 68000);
      expect(parsePaise('1,250.5'), 125050);
      expect(parsePaise('₹ 99.99'), 9999);
      expect(parsePaise('.5'), 50);
      expect(parsePaise('0.07'), 7);
      expect(parsePaise('100000000'), 10000000000);
    });

    test('invalid input is null', () {
      for (final s in <String>['', ' ', '.', 'abc', '1.234', '-5', '1.2.3', '1e5']) {
        expect(parsePaise(s), isNull, reason: s);
      }
      expect(parsePaise('1234567890123'), isNull); // absurdly long
    });
  });

  group('paiseFromWire and paiseToWire', () {
    test('decimal numbers of the wire map to exact paise', () {
      expect(paiseFromWire(1500.00), 150000);
      expect(paiseFromWire(799.99), 79999);
      expect(paiseFromWire(0.07), 7);
      expect(paiseFromWire(1.15), 115);
      expect(paiseFromWire(4.35), 435); // 4.35 * 100 = 434.99999999999994 in doubles
      expect(paiseFromWire(8.2), 820);
      expect(paiseFromWire(12), 1200);
      expect(paiseFromWire('1500.10'), 150010);
      expect(paiseFromWire(null), isNull);
      expect(paiseFromWire(double.nan), isNull);
      expect(paiseFromWire(true), isNull);
    });

    test('every paise value up to a lakh round-trips through the wire', () {
      for (var p = 0; p <= 100000; p++) {
        expect(paiseFromWire(paiseToWire(p)), p, reason: '$p');
      }
    });

    test('the largest plan total (10 crore) and a few big values round-trip',
        () {
      for (final p in <int>[
        maxPlanTotalPaise,
        maxPlanTotalPaise - 1,
        999999999,
        1234567891,
        maxAllocationPaise,
      ]) {
        expect(paiseFromWire(paiseToWire(p)), p, reason: '$p');
      }
    });

    test('the JSON text of an amount is the plain decimal', () {
      expect('${paiseToWire(79999)}', '799.99');
      expect('${paiseToWire(5000000)}', '50000');
      expect('${paiseToWire(5)}', '0.05');
      expect('${paiseToWire(10)}', '0.1');
    });
  });

  group('sums are exact where doubles drift', () {
    test('ten allocations of 0.10 add to exactly 1.00', () {
      final doubles = List<double>.filled(10, 0.1).fold(0.0, (a, b) => a + b);
      expect(doubles == 1.0, isFalse); // the bug this module avoids
      final paise = List<int>.filled(10, 10).fold(0, (a, b) => a + b);
      expect(paise, 100);
      expect(formatPaise(paise), '₹1');
    });

    test('allocated equal to total is not over, one paisa more is', () {
      const total = 1000033; // 10000.33
      final parts = <int>[333333, 333333, 333367];
      expect(parts.fold(0, (a, b) => a + b), total);
      expect(parts.fold(0, (a, b) => a + b) > total, isFalse);
      expect(parts.fold(0, (a, b) => a + b) + 1 > total, isTrue);
    });
  });

  group('formatPaise', () {
    test('matches formatInr rules', () {
      expect(formatPaise(0), '₹0');
      expect(formatPaise(68000), '₹680');
      expect(formatPaise(68050), '₹680.50');
      expect(formatPaise(68000, fixedDecimals: true), '₹680.00');
      expect(formatPaise(12500050), '₹1,25,000.50');
      expect(formatPaise(-125000), '−₹1,250');
      expect(formatPaise(-1), '−₹0.01');
      expect(formatPaise(8500000, showPlus: true), '+₹85,000');
      expect(formatPaise(10000000000), '₹10,00,00,000');
    });

    test('agrees with formatInr for many values', () {
      for (var p = -5000; p <= 250000; p += 37) {
        expect(formatPaise(p), formatInr(p / 100), reason: '$p');
      }
    });
  });

  group('paiseToInputText', () {
    test('plain editable text', () {
      expect(paiseToInputText(1250000), '12500');
      expect(paiseToInputText(1250050), '12500.5');
      expect(paiseToInputText(79999), '799.99');
      expect(paiseToInputText(5), '0.05');
      expect(paiseToInputText(0), '0');
      expect(parsePaise(paiseToInputText(1250050)), 1250050);
    });
  });

  group('percentOf', () {
    test('half up, integers only, zero denominator is 0', () {
      expect(percentOf(88, 100), 88);
      expect(percentOf(1, 3), 33);
      expect(percentOf(2, 3), 67);
      expect(percentOf(1, 8), 13); // 12.5 rounds half up
      expect(percentOf(5, 0), 0);
      expect(percentOf(380000, 1000000), 38);
    });
  });

  group('budgetStatusFor (server rule, exact)', () {
    BudgetStatus s(int spent, int allocated, [int? t]) => budgetStatusFor(
        spentPaise: spent, allocatedPaise: allocated, thresholdPct: t);

    test('OK below the threshold, NEARING at it, OVER above 100%', () {
      expect(s(7999, 10000), BudgetStatus.ok); // 79.99 %
      expect(s(8000, 10000), BudgetStatus.nearing); // exactly 80 %
      expect(s(10000, 10000), BudgetStatus.nearing); // exactly 100 %
      expect(s(10001, 10000), BudgetStatus.over); // one paisa over
    });

    test('thresholds 75 and 90', () {
      expect(s(7499, 10000, 75), BudgetStatus.ok);
      expect(s(7500, 10000, 75), BudgetStatus.nearing);
      expect(s(8999, 10000, 90), BudgetStatus.ok);
      expect(s(9000, 10000, 90), BudgetStatus.nearing);
    });

    test('compares exactly, not on a rounded percent', () {
      // 79.996 % rounds to 80.00 but is still OK.
      expect(s(79996, 100000), BudgetStatus.ok);
      expect(s(80000, 100000), BudgetStatus.nearing);
    });

    test('nothing allocated: any spending is OVER', () {
      expect(s(1, 0), BudgetStatus.over);
      expect(s(0, 0), BudgetStatus.ok);
    });
  });

  group('PlanMonth', () {
    test('period, label, neighbours, ordering', () {
      const m = PlanMonth(2026, 11);
      expect(m.period, '2026-11');
      expect(m.label, 'November 2026');
      expect(m.previous, const PlanMonth(2026, 10));
      expect(m.next, const PlanMonth(2026, 12));
      expect(const PlanMonth(2026, 12).next, const PlanMonth(2027, 1));
      expect(const PlanMonth(2026, 1).previous, const PlanMonth(2025, 12));
      expect(const PlanMonth(2026, 1).compareTo(const PlanMonth(2025, 12)), 1);
      expect(PlanMonth.tryParse('2026-03'), const PlanMonth(2026, 3));
      expect(PlanMonth.tryParse('2026-13'), isNull);
      expect(PlanMonth.tryParse('26-3'), isNull);
      expect(PlanMonth.tryParse(null), isNull);
      expect(const PlanMonth(2026, 3).period, '2026-03');
    });

    test('supported range is 2020-01 .. 2100-12', () {
      expect(const PlanMonth(2020, 1).hasPrevious, isFalse);
      expect(const PlanMonth(2020, 2).hasPrevious, isTrue);
      expect(const PlanMonth(2100, 12).hasNext, isFalse);
      expect(const PlanMonth(2100, 11).hasNext, isTrue);
      expect(const PlanMonth(2019, 12).isSupported, isFalse);
    });
  });
}
