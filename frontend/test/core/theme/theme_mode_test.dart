import 'package:spenticals/app/spenticals_app.dart';
import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/theme_mode_controller.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import '../../support/page_harness.dart';

void main() {
  storeRegressionTests();
  setUpAll(loadRoboto);

  group('parse / serialize', () {
    test('known values and garbage', () {
      expect(parseThemeMode('light'), ThemeMode.light);
      expect(parseThemeMode('dark'), ThemeMode.dark);
      expect(parseThemeMode('system'), ThemeMode.system);
      expect(parseThemeMode(null), ThemeMode.system);
      expect(parseThemeMode('"dark"'), ThemeMode.system); // wrong encoding
      expect(parseThemeMode('purple'), ThemeMode.system);
      for (final m in ThemeMode.values) {
        expect(parseThemeMode(themeModeToString(m)), m);
      }
    });
  });

  group('controller + persistence', () {
    test('default is system', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(await loadSavedThemeMode(), ThemeMode.system);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(themeModeProvider), ThemeMode.system);
    });

    test('set applies immediately and persists; restore reads it back',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(
          await c.read(themeModeProvider.notifier).set(ThemeMode.dark), isTrue);
      expect(c.read(themeModeProvider), ThemeMode.dark);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(themeModePrefKey), 'dark');
      expect(await loadSavedThemeMode(), ThemeMode.dark);
    });

    test('a stored garbage value falls back to system', () async {
      SharedPreferences.setMockInitialValues(
          <String, Object>{themeModePrefKey: 'zzz'});
      expect(await loadSavedThemeMode(), ThemeMode.system);
    });

    test('a pre-seeded value is the initial mode', () async {
      SharedPreferences.setMockInitialValues(
          <String, Object>{themeModePrefKey: 'light'});
      final mode = await loadSavedThemeMode();
      final c = ProviderContainer(
          overrides: [initialThemeModeProvider.overrideWithValue(mode)]);
      addTearDown(c.dispose);
      expect(c.read(themeModeProvider), ThemeMode.light);
    });
  });

  group('themes', () {
    test('both builders carry their BmColors extension', () {
      expect(buildDarkTheme().extension<BmColors>(), BmColors.dark);
      expect(buildLightTheme().extension<BmColors>(), BmColors.light);
      expect(buildDarkTheme().brightness, Brightness.dark);
      expect(buildLightTheme().brightness, Brightness.light);
      expect(
          buildLightTheme().scaffoldBackgroundColor, BmColors.light.background);
    });
  });

  group('app follows the mode', () {
    Future<Brightness> pumpApp(WidgetTester tester, ThemeMode initial,
        {Brightness platform = Brightness.dark}) async {
      tester.platformDispatcher.platformBrightnessTestValue = platform;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          initialThemeModeProvider.overrideWithValue(initial),
          authSessionControllerProvider.overrideWith(() => FakeSession(null)),
        ],
        child: const SpenticalsApp(),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final ctx = tester.element(find.byType(Router<Object>).first);
      return Theme.of(ctx).brightness;
    }

    testWidgets('system follows the device', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(
          await pumpApp(tester, ThemeMode.system, platform: Brightness.light),
          Brightness.light);
      expect(await pumpApp(tester, ThemeMode.system, platform: Brightness.dark),
          Brightness.dark);
    });

    testWidgets('explicit modes override the device', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(await pumpApp(tester, ThemeMode.light, platform: Brightness.dark),
          Brightness.light);
      expect(await pumpApp(tester, ThemeMode.dark, platform: Brightness.light),
          Brightness.dark);
    });
  });

  group('Appearance row and sheet (UX-THEME-2)', () {
    Future<ProviderContainer> openSheet(WidgetTester tester,
        {List<Override> overrides = const []}) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000), overrides: overrides);
      drainOverflow(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^Appearance')));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(
          tester.element(find.byType(Scaffold).first));
    }

    testWidgets('v2: row leads the App section (before Language) and shows the current mode',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await pumpAppPage(tester, '/profile', const ProfilePage(),
          size: const Size(430, 2000));
      drainOverflow(tester);
      final language = tester.getTopLeft(find.text('Language'));
      final appearance = tester.getTopLeft(find.text('Appearance'));
      expect(appearance.dy, lessThan(language.dy));
      expect(find.text('System default'), findsOneWidget);
    });

    testWidgets('choosing Light applies instantly, persists, sheet stays open',
        (tester) async {
      final handle = tester.ensureSemantics();
      final container = await openSheet(tester);
      expect(
          find.text(
              'Choose how Spenticals looks. System default follows your device setting.'),
          findsOneWidget);
      expect(find.text('Matches your device setting'), findsOneWidget);

      await tester.tap(find.text('Light').last);
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.light);
      expect(find.text('Always light'), findsOneWidget); // sheet still open
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(themeModePrefKey), 'light');
      expect(find.textContaining("Couldn't save"), findsNothing);

      await tester.tap(find.text('Dark').last);
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.dark);
      expect(prefs.getString(themeModePrefKey), 'dark');
      handle.dispose();
    });

    testWidgets('radio rows are labelled and 48dp+; close button works',
        (tester) async {
      final handle = tester.ensureSemantics();
      await openSheet(tester);
      final sem =
          tester.getSemantics(find.byType(RadioListTile<ThemeMode>).first);
      expect(sem.label, contains('System default'));
      expect(sem.label, contains('Matches your device setting'));
      for (final t in <String>['System default', 'Light', 'Dark']) {
        expect(
            tester
                .getSize(find.ancestor(
                    of: find.text(t).last,
                    matching: find.byType(RadioListTile<ThemeMode>)))
                .height,
            greaterThanOrEqualTo(64));
      }
      expect(tester.getSize(find.byTooltip('Close')).shortestSide,
          greaterThanOrEqualTo(48));
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Always light'), findsNothing);
      handle.dispose();
    });

    testWidgets(
        'a failed save shows an inline live-region alert, theme still applies',
        (tester) async {
      final handle = tester.ensureSemantics();
      final container = await openSheet(tester, overrides: [
        themeModeStoreProvider.overrideWithValue(_FailingStore()),
      ]);
      await tester.tap(find.text('Light').last);
      await tester.pumpAndSettle();
      expect(
          container.read(themeModeProvider), ThemeMode.light); // applied anyway
      expect(
          find.text(
              "Couldn't save your choice. It's applied for now, but may reset the next time you open Spenticals."),
          findsOneWidget);
      expect(find.bySemanticsLabel(RegExp("^Couldn't save your choice")),
          findsOneWidget);
      handle.dispose();
    });
  });
}

class _FailingStore implements ThemeModeStore {
  @override
  Future<bool> save(ThemeMode mode) async => false;
}

// FE-065 regression: the real shared_preferences store must report true and write the key, and report false (not
// throw) only when the platform storage genuinely fails.
void storeRegressionTests() {
  group('SharedPreferencesThemeModeStore (FE-065)', () {
    test('save writes the key and returns true for every mode', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const store = SharedPreferencesThemeModeStore();
      for (final m in ThemeMode.values) {
        expect(await store.save(m), isTrue);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(themeModePrefKey), themeModeToString(m));
        expect(await loadSavedThemeMode(), m);
      }
    });

    test('a failing disk returns false instead of throwing', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      SharedPreferencesStorePlatform.instance = _ThrowingStore();
      SharedPreferences.resetStatic();
      addTearDown(() {
        SharedPreferences.resetStatic();
        SharedPreferences.setMockInitialValues(<String, Object>{});
      });
      expect(await const SharedPreferencesThemeModeStore().save(ThemeMode.dark),
          isFalse);
      // a fresh start (cache dropped) still reads System: nothing reached the disk
      SharedPreferences.resetStatic();
      expect(await loadSavedThemeMode(), ThemeMode.system);
    });
  });
}

class _ThrowingStore extends InMemorySharedPreferencesStore {
  _ThrowingStore() : super.empty();
  @override
  Future<bool> setValue(String valueType, String key, Object value) =>
      throw StateError('storage unavailable');
}
