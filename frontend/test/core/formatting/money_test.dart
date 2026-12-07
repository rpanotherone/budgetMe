import 'package:spenticals/core/formatting/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatInr', () {
    test('Indian grouping', () {
      expect(formatInr(0), '₹0');
      expect(formatInr(5), '₹5');
      expect(formatInr(680), '₹680');
      expect(formatInr(1000), '₹1,000');
      expect(formatInr(42800), '₹42,800');
      expect(formatInr(125000.5), '₹1,25,000.50');
      expect(formatInr(482300), '₹4,82,300');
      expect(formatInr(12345678), '₹1,23,45,678');
      expect(formatInr(1234567890123), '₹12,34,56,78,90,123');
    });
    test('decimal rule', () {
      expect(formatInr(680), '₹680');
      expect(formatInr(680.5), '₹680.50');
      expect(formatInr(680.05), '₹680.05');
      expect(formatInr(680, fixedDecimals: true), '₹680.00');
      expect(formatInr(0.999), '₹1');
      expect(formatInr(0.004), '₹0');
      expect(formatInr(2.675), '₹2.68');
    });
    test('negatives and plus', () {
      expect(formatInr(-1250), '−₹1,250');
      expect(formatInr(-0.5), '−₹0.50');
      expect(formatInr(-0.001), '₹0');
      expect(formatInr(85000, showPlus: true), '+₹85,000');
      expect(formatInr(0, showPlus: true), '₹0');
      expect(formatInr(-680, showPlus: true), '−₹680');
    });
    test('non finite', () {
      expect(formatInr(double.nan), '—');
      expect(formatInr(double.infinity), '—');
    });
  });

  group('parseMoneyInput', () {
    test('valid', () {
      expect(parseMoneyInput('680'), 680);
      expect(parseMoneyInput('1,250.5'), 1250.5);
      expect(parseMoneyInput('₹ 99.99'), 99.99);
      expect(parseMoneyInput('.5'), 0.5);
    });
    test('invalid', () {
      expect(parseMoneyInput(''), isNull);
      expect(parseMoneyInput('abc'), isNull);
      expect(parseMoneyInput('1.234'), isNull);
      expect(parseMoneyInput('-5'), isNull);
      expect(parseMoneyInput('1.2.3'), isNull);
      expect(parseMoneyInput('1e5'), isNull);
    });
  });
}
