import 'package:flutter_test/flutter_test.dart';

import 'known_bugs.dart';
import 'ui_harness.dart';

/// UI-L*/UI-T*: every screen at every supported width, plus landscape and enlarged system text: no RenderFlex
/// overflow and no other framework error. Uses the real Roboto font (Ahem is far wider and would give false overflows).
void main() {
  setUpAll(loadRoboto);

  const widths = <double>[320, 360, 390, 430, 600, 768, 1024, 1440];
  for (final route in allScreens.keys) {
    for (final w in widths) {
      final key = 'layout:$route@${w.toInt()}';
      uiTest(
          'UI-L1 $route @${w.toInt()}px: no overflow / no errors${bugTag(key)}',
          skip: skipFor(key), (tester) async {
        final app = await pumpUi(tester, route, width: w, height: 844);
        expect(robotoLoaded, isTrue, reason: 'Roboto must load');
        expectClean(app, key);
      });
    }
    final lk = 'layout:$route@844x390';
    uiTest(
        'UI-L2 $route landscape 844x390: no overflow / no errors${bugTag(lk)}',
        skip: skipFor(lk), (tester) async {
      final app = await pumpUi(tester, route, width: 844, height: 390);
      expectClean(app, lk);
    });
    for (final scale in <double>[1.3, 2.0]) {
      for (final w in <double>[360, 390]) {
        final sk = 'scale:$route@${w.toInt()}x$scale';
        uiTest(
            'UI-T1 $route @${w.toInt()}px text scale $scale: no overflow / no errors${bugTag(sk)}',
            skip: skipFor(sk), (tester) async {
          final app = await pumpUi(
              tester, route, width: w, height: 844, textScale: scale);
          expectClean(app, sk);
        });
      }
    }
  }
}
