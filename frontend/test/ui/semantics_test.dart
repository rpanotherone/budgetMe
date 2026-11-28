import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'known_bugs.dart';
import 'ui_harness.dart';

/// UI-A*: semantics-tree checks on every screen: every tappable control has an accessible name, one node per
/// control (no nested duplicates), and touch targets are at least 44 px (WCAG 2.5.5 / Material 48 dp guidance).
void main() {
  setUpAll(loadRoboto);

  for (final route in allScreens.keys) {
    final signedIn = route != '/' &&
        route != '/register' &&
        route != '/otp' &&
        route != '/forgot-password';

    uiTest('UI-A2 $route: every tappable control has an accessible name${bugTag('name:$route')}',
        skip: skipFor('name:$route'), (tester) async {
      final handle = tester.ensureSemantics();
      final app = await pumpUi(tester, route, signedIn: signedIn);
      final unnamed = <String>[];
      for (final n in semanticsNodes(tester)) {
        if (!isTappable(n)) continue;
        final d = n.getSemanticsData();
        if (d.label.trim().isEmpty &&
            d.tooltip.trim().isEmpty &&
            d.value.trim().isEmpty &&
            d.hint.trim().isEmpty) {
          final r = absoluteRect(n);
          unnamed.add('${r.width.round()}x${r.height.round()} at ${r.topLeft}');
        }
      }
      app.finish();
      expect(unnamed, isEmpty, reason: 'unnamed tappable nodes on $route');
      handle.dispose();
    });

    uiTest('UI-A3 $route: touch targets >= 44x44${bugTag('target:$route')}',
        skip: skipFor('target:$route'), (tester) async {
      final handle = tester.ensureSemantics();
      final app = await pumpUi(tester, route, signedIn: signedIn);
      final small = <String>[];
      for (final n in semanticsNodes(tester)) {
        if (!isTappable(n)) continue;
        final r = absoluteRect(n);
        // chips cut by a horizontal scroller (right edge at the 16 px page padding) report a clipped width
        // only controls fully inside the 390x844 view: scrolled-off nodes are clipped and report fake sizes
        const nav = ['Home', 'Budget', 'Activity', 'Profile'];
        if (r.top < 0 || r.right >= 372 || (r.bottom > 760 && !nav.contains(n.label))) continue;
        if (r.width < 44 || r.height < 44) {
          small.add('"${n.label}" ${r.width.round()}x${r.height.round()} @${r.left.round()},${r.top.round()}');
        }
      }
      app.finish();
      expect(small, isEmpty, reason: 'controls smaller than 44 px on $route');
      handle.dispose();
    });

    uiTest('UI-A4 $route: one semantics node per control (no tappable ancestor/descendant pairs with the same name)${bugTag('dup:$route')}',
        skip: skipFor('dup:$route'), (tester) async {
      final handle = tester.ensureSemantics();
      final app = await pumpUi(tester, route, signedIn: signedIn);
      final dups = <String>[];
      void walk(SemanticsNode n, List<SemanticsNode> tappableAncestors) {
        final mine = isTappable(n);
        if (mine) {
          for (final a in tappableAncestors) {
            if (a.label.isNotEmpty && a.label == n.label) dups.add(n.label);
          }
        }
        n.visitChildren((c) {
          walk(c, mine ? [...tappableAncestors, n] : tappableAncestors);
          return true;
        });
      }

      walk(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!, []);
      app.finish();
      expect(dups, isEmpty);
      handle.dispose();
    });
  }

  uiTest('UI-A5 form fields are exposed as text fields with their visible label as the name (register)',
      (tester) async {
    final handle = tester.ensureSemantics();
    final app = await pumpUi(tester, '/register', signedIn: false);
    final named = semanticsNodes(tester)
        .where((n) => n.getSemanticsData().flagsCollection.isTextField)
        .map((n) => n.label)
        .toList();
    app.finish();
    for (final label in ['Full name', 'Email address', 'Phone number', 'Password']) {
      expect(named.where((l) => l.contains(label)), isNotEmpty, reason: label);
    }
    handle.dispose();
  });
}
