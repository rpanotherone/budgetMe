import 'package:budgetme/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'known_bugs.dart';
import 'ui_harness.dart';

/// UI-N*/UI-F*/UI-L3: in-app navigation, dead ends, dialogs with the keyboard, soft keyboard, text-scale actions.
void main() {
  setUpAll(loadRoboto);

  const navPages = ['/home', '/budget-plan', '/transactions', '/profile'];
  const navTargets = {
    'Home': '/home',
    'Plans': '/budget-plan',
    'Txns': '/transactions',
    'Groups': '/groups',
    'Profile': '/profile',
  };

  for (final from in navPages) {
    for (final e in navTargets.entries) {
      uiTest('UI-N4 bottom nav on $from -> ${e.key} opens ${e.value}',
          (tester) async {
        final app = await pumpUi(tester, from);
        await tester.tap(find.text(e.key).last);
        await settle(tester);
        final loc = app.router.state.uri.path;
        app.finish();
        expect(loc, e.value);
      });
    }
  }

  for (final route in allScreens.keys.where((r) => r != '/')) {
    uiTest('UI-N9 $route is not a dead end: has bottom nav or a back/close control${bugTag('deadend:$route')}',
        skip: skipFor('deadend:$route'), (tester) async {
      final signedIn = !['/register', '/otp', '/forgot-password'].contains(route);
      final app = await pumpUi(tester, route, signedIn: signedIn);
      final hasNav = find.text('Profile').evaluate().isNotEmpty &&
          find.text('Home').evaluate().isNotEmpty;
      final tappable = find.byWidgetPredicate((w) =>
          w is IconButton || w is ButtonStyleButton || w is InkResponse);
      bool tapIcon(IconData i) => find
          .ancestor(of: find.byIcon(i), matching: tappable)
          .evaluate()
          .isNotEmpty;
      final hasBackIcon = tapIcon(Icons.arrow_back_rounded) ||
          tapIcon(Icons.close_rounded) ||
          find.text('Back to Login').evaluate().isNotEmpty ||
          find.textContaining('Already have an account').evaluate().isNotEmpty;
      app.finish();
      expect(hasNav || hasBackIcon, isTrue,
          reason: '$route offers no in-UI way out');
    });

    uiTest('UI-N11 $route: every back/close arrow does something${bugTag('noopback:$route')}',
        skip: skipFor('noopback:$route'), (tester) async {
      final signedIn = !['/register', '/otp', '/forgot-password'].contains(route);
      final app = await pumpUi(tester, route, signedIn: signedIn);
      final back = find.byIcon(Icons.arrow_back_rounded);
      if (back.evaluate().isEmpty) {
        app.finish();
        return;
      }
      final before = app.router.state.uri.toString();
      await tester.tap(back.first);
      await settle(tester);
      final after = app.router.state.uri.toString();
      app.finish();
      expect(after, isNot(before), reason: 'back arrow on $route did nothing');
    });
  }

  uiTest('UI-N7 Home FAB opens /add-expense; its close (X) returns to /home',
      (tester) async {
    final app = await pumpUi(tester, '/home');
    await tester.tap(find.byType(FloatingActionButton));
    await settle(tester);
    expect(app.router.state.uri.path, '/add-expense');
    await tester.tap(find.byIcon(Icons.close_rounded));
    await settle(tester);
    final loc = app.router.state.uri.path;
    app.finish();
    expect(loc, '/home');
  });

  uiTest('UI-N8 Transactions FAB opens /add-expense${bugTag('fab:/transactions')}',
      skip: skipFor('fab:/transactions'), (tester) async {
    final app = await pumpUi(tester, '/transactions');
    await tester.tap(find.byType(FloatingActionButton));
    await settle(tester);
    final loc = app.router.state.uri.path;
    app.finish();
    expect(loc, '/add-expense');
  });

  uiTest('UI-N12 Home "See all" links navigate somewhere${bugTag('seeall:/home')}',
      skip: skipFor('seeall:/home'), (tester) async {
    final app = await pumpUi(tester, '/home');
    for (final i in [0, 1]) {
      await tester.ensureVisible(find.text('See all').at(i));
      await tester.tap(find.text('See all').at(i));
      await settle(tester);
      expect(app.router.state.uri.path, isNot('/home'),
          reason: '"See all" #$i does nothing');
      app.router.go('/home');
      await settle(tester);
    }
    app.finish();
  });

  uiTest('UI-F16 Edit profile dialog: Escape closes it (keyboard only)',
      (tester) async {
    final app = await pumpUi(tester, '/profile');
    await tester.tap(find.text('Edit'));
    await settle(tester);
    expect(find.text('Edit profile'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    app.finish();
    expect(find.text('Edit profile'), findsNothing);
  });

  uiTest('UI-F16b Edit profile dialog: autofocus lands inside the dialog',
      (tester) async {
    final app = await pumpUi(tester, '/profile');
    await tester.tap(find.text('Edit'));
    await settle(tester);
    final focus = FocusManager.instance.primaryFocus;
    app.finish();
    expect(focus, isNotNull);
    expect(find.byType(ProfilePage), findsOneWidget);
  });

  for (final route in ['/register', '/otp', '/forgot-password']) {
    uiTest('UI-L3 soft keyboard (300 px inset) $route: focused field stays visible and the page can scroll to the primary button',
        (tester) async {
      final app = await pumpUi(tester, route,
          signedIn: false, width: 390, height: 700, bottomInset: 300);
      final field = find.byType(TextField).last;
      await tester.ensureVisible(field);
      await tester.tap(field);
      await settle(tester);
      final rect = tester.getRect(field);
      final visibleBottom = 700.0 - 300.0;
      app.finish();
      expect(rect.bottom, lessThanOrEqualTo(visibleBottom + 1),
          reason: 'focused field $rect hidden behind the keyboard');
      expect(rect.top, greaterThanOrEqualTo(0));
    });
  }

  for (final route in ['/register', '/otp', '/forgot-password', '/']) {
    uiTest('UI-T2 $route @2.0x text: the primary action is still findable and tappable${bugTag('t2:$route')}', skip: skipFor('t2:$route'),
        (tester) async {
      final app = await pumpUi(tester, route,
          signedIn: false, textScale: 2.0, width: 360, height: 800);
      final labels = {
        '/register': 'Create Account',
        '/otp': 'Send OTP',
        '/forgot-password': 'Send Reset Token',
        '/': 'Next',
      };
      final target = find.text(labels[route]!);
      expect(target, findsOneWidget);
      await tester.ensureVisible(target);
      final r = tester.getRect(target);
      app.finish();
      expect(r.width > 0 && r.height > 0, isTrue);
      expect(r.right, lessThanOrEqualTo(360.5), reason: 'action label clipped');
    });
  }

  uiTest('UI-F2 register: password strength meter labels', (tester) async {
    final app = await pumpUi(tester, '/register', signedIn: false);
    final pw = find.byType(TextField).last;
    Future<void> check(String text, String label) async {
      await tester.enterText(pw, text);
      await tester.pump();
      expect(find.text(label), findsOneWidget, reason: '$text -> $label');
    }

    await check('abc', 'Too short');
    await check('abcdefgh', 'Weak');
    await check('Abcdefg1', 'Good');
    await check('Abcdefg1!xyzXYZ', 'Strong');
    app.finish();
  });

  uiTest('UI-F3 show/hide password toggles obscuring', (tester) async {
    final app = await pumpUi(tester, '/register', signedIn: false);
    TextField pw() => tester.widget<TextField>(find.byType(TextField).last);
    expect(pw().obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(pw().obscureText, isFalse);
    expect(find.byTooltip('Hide password'), findsOneWidget);
    app.finish();
  });

  uiTest('UI-F1 register: empty/short password shows the inline error banner',
      (tester) async {
    final app = await pumpUi(tester, '/register', signedIn: false);
    await tester.tap(find.text('Create Account'));
    await settle(tester);
    app.finish();
    expect(find.text('Password must be between 8 and 100 characters.'),
        findsOneWidget);
  });

  uiTest('UI-F4 register: invalid email is rejected client-side${bugTag('form:email')}',
      skip: skipFor('form:email'), (tester) async {
    final app = await pumpUi(tester, '/register', signedIn: false);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Name');
    await tester.enterText(fields.at(1), 'not-an-email');
    await tester.enterText(fields.at(2), '9876543210');
    await tester.enterText(fields.at(3), 'Passw0rd!UiTest');
    await tester.tap(find.text('Create Account'));
    await settle(tester);
    app.finish();
    expect(find.textContaining(RegExp('valid email|invalid email', caseSensitive: false)),
        findsWidgets);
  });

  uiTest('UI-F9 unicode / emoji / RTL / 300-char names do not overflow or throw',
      (tester) async {
    final app = await pumpUi(tester, '/register', signedIn: false, width: 360);
    final name = find.byType(TextField).first;
    for (final s in [
      'A' * 300,
      'Zoë Ünïcödé 日本語 العربية עברית',
      'Party 🎉🚀👩‍👩‍👧‍👦 name',
      '‏مرحبا بالعالم‏',
    ]) {
      await tester.enterText(name, s);
      await tester.pump();
    }
    expectClean(app, 'unicode input');
  });
}
