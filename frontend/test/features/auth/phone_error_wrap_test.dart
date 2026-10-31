import 'package:budgetme/core/validation/validators.dart';
import 'package:budgetme/core/widgets/inputs/bm_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// FE-069: the inline phone error wraps (never truncates) at 390 px, also with enlarged text.
void main() {
  for (final scale in <double>[1.0, 1.3, 2.0]) {
    testWidgets('phone error wraps at 390 px, text scale $scale', (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      const message = 'Enter a valid phone number, for example +919876543210.';
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
                size: const Size(390, 800), textScaler: TextScaler.linear(scale)),
            child: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: BmTextField(
                    label: 'Phone number', hint: '9876543210', errorText: message),
              ),
            ),
          ),
        ),
      );
      final text = tester.widget<Text>(find.text(message));
      // Taller than one line of 12 px text at this scale means it wrapped.
      expect(tester.getSize(find.text(message)).height, greaterThan(12 * 1.2 * scale));
      expect(tester.takeException(), isNull);
    });
  }
  test('message constant matches the design copy', () {
    expect(phoneError,
        'Enter a valid phone number, for example +919876543210.');
  });
}
