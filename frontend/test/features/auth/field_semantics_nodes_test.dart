import 'package:budgetme/features/auth/presentation/pages/forgot_password_page.dart';
import 'package:budgetme/features/auth/presentation/pages/otp_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/auth_fakes.dart';

/// FE-076 / FE-077: each real input is exactly one named text-field node (no separate unnamed twin), and the OTP
/// page has no extra unnamed tappable node over the code field.
void main() {
  Iterable<SemanticsNode> allNodes(SemanticsNode root) sync* {
    yield root;
    final kids = <SemanticsNode>[];
    root.visitChildren((c) {
      kids.add(c);
      return true;
    });
    for (final k in kids) {
      yield* allNodes(k);
    }
  }

  List<SemanticsNode> textFieldNodes(WidgetTester tester) => allNodes(
          tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!)
      .where((n) => n.getSemanticsData().hasFlag(SemanticsFlag.isTextField))
      .toList();

  testWidgets('forgot step 2: every text-field node is named', (tester) async {
    final handle = tester.ensureSemantics();
    final repo = FakeAuthRepository();
    await pumpPage(tester, const ForgotPasswordPage(), repo);
    await tester.enterText(find.byType(TextField).first, 'ada@example.com');
    await tester.tap(find.text('Send Reset Token'));
    await tester.pumpAndSettle();
    final nodes = textFieldNodes(tester);
    expect(nodes.length, 2);
    final labels = nodes.map((n) => n.getSemanticsData().label).toList();
    expect(labels, <Matcher>[contains('Email or phone'), contains('Reset token')]);
    handle.dispose();
  });

  testWidgets('otp: one named code field, no unnamed tappable duplicate',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpPage(tester, const OtpPage(), FakeAuthRepository());
    for (final n in textFieldNodes(tester)) {
      expect(n.getSemanticsData().label, isNotEmpty);
    }
    final unnamedTappable = allNodes(
            tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!)
        .where((n) {
      final d = n.getSemanticsData();
      return d.hasAction(SemanticsAction.tap) &&
          d.label.isEmpty &&
          d.tooltip.isEmpty &&
          !d.hasFlag(SemanticsFlag.isTextField);
    });
    expect(unnamedTappable, isEmpty);
    for (var i = 1; i <= 6; i++) {
      expect(find.bySemanticsLabel('Digit $i of 6'), findsOneWidget);
    }
    handle.dispose();
  });
}
