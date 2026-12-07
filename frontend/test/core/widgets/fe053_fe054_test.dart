import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/widgets/feedback/bm_error_banner.dart';
import 'package:spenticals/core/widgets/inputs/autocomplete_token.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: buildDarkTheme(),
      home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
    );

void main() {
  test('FE-053: autofill hints map to HTML autocomplete tokens', () {
    expect(autocompleteTokenFor(const [AutofillHints.name]), 'name');
    expect(autocompleteTokenFor(const [AutofillHints.telephoneNumber]), 'tel');
    expect(autocompleteTokenFor(const [AutofillHints.newPassword]), 'new-password');
    expect(autocompleteTokenFor(const [AutofillHints.password]), 'current-password');
    expect(autocompleteTokenFor(const [AutofillHints.oneTimeCode]), 'one-time-code');
    expect(autocompleteTokenFor(const [AutofillHints.email]), 'email');
    expect(autocompleteTokenFor(null), isNull);
    expect(autocompleteIdentifierFor(const [AutofillHints.name]), 'bm-autocomplete:name');
  });

  testWidgets('FE-053: BmTextField exposes the autocomplete identifier', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_wrap(const BmTextField(
      label: 'Phone number',
      hint: '9876543210',
      autofillHints: <String>[AutofillHints.telephoneNumber],
    )));
    final node = tester.getSemantics(find.bySemanticsLabel(RegExp('Phone number')));
    expect(node.identifier, 'bm-autocomplete:tel');
    handle.dispose();
  });

  testWidgets('FE-054: error banner is an alert node and is announced', (tester) async {
    final handle = tester.ensureSemantics();
    final announced = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
        SystemChannels.accessibility, (dynamic m) async {
      final data = (m as Map)['data'];
      if (data is Map && data['message'] != null) announced.add(data['message'] as String);
      return null;
    });
    await tester.pumpWidget(_wrap(const BmErrorBanner(message: 'Invalid credentials')));
    await tester.pump();
    final node = tester.getSemantics(find.bySemanticsLabel('Invalid credentials'));
    expect(node.role, SemanticsRole.alert);
    expect(announced, contains('Invalid credentials'));
    handle.dispose();
  });

  testWidgets('FE-054: field error is an alert node', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_wrap(const BmTextField(
      label: 'Email address',
      hint: 'you@example.com',
      errorText: 'Enter your email address.',
    )));
    await tester.pump();
    final node = tester.getSemantics(find.bySemanticsLabel('Enter your email address.'));
    expect(node.role, SemanticsRole.alert);
    handle.dispose();
  });
}
