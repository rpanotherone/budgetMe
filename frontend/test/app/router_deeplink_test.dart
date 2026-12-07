import 'package:spenticals/app/router.dart';
import 'package:flutter_test/flutter_test.dart';

String? _r(
  String loc, {
  bool loading = false,
  bool auth = false,
  bool seen = true,
  bool offline = false,
  String? full,
  String? from,
}) =>
    resolveRedirect(
      location: loc,
      sessionLoading: loading,
      authenticated: auth,
      onboardingSeen: seen,
      sessionKeptOffline: offline,
      fullLocation: full ?? loc,
      from: from,
    );

void main() {
  group('FE-029: direct /register intentionally skips onboarding', () {
    for (final loc in <String>['/register', '/register?mode=login']) {
      test('first launch (onboarding not seen) at $loc stays put', () {
        expect(_r(Uri.parse(loc).path, seen: false, full: loc), isNull);
      });
    }
    test('but a protected page on first launch goes to onboarding', () {
      expect(_r('/profile', seen: false), '/');
    });
    test('and a first launch through splash goes to onboarding', () {
      expect(_r('/splash', seen: false), '/');
    });
  });

  group('FE-016: the offline Retry keeps the deep-link target', () {
    test('splash with from=/profile while offline -> login form carrying from',
        () {
      final r = _r('/splash', offline: true, from: '/profile');
      expect(r, '/register?mode=login&from=%2Fprofile');
    });

    test('a protected page opened while offline carries itself', () {
      final r =
          _r('/transactions', offline: true, full: '/transactions?mock=empty');
      expect(
          r,
          '/register?mode=login&from='
          '${Uri.encodeQueryComponent('/transactions?mock=empty')}');
    });

    test('online + signed out never adds from', () {
      expect(_r('/profile'), '/register');
      expect(_r('/splash', from: '/profile'), '/register');
    });

    test('once signed in on the login screen the user continues to from', () {
      expect(_r('/register', auth: true, from: '/profile'), '/profile');
      expect(_r('/register', auth: true, from: '/transactions?mock=empty'),
          '/transactions?mock=empty');
    });

    test('unsafe or public from targets fall back to /home', () {
      expect(
          _r('/register', auth: true, from: 'https://evil.example'), '/home');
      expect(_r('/register', auth: true, from: '//evil.example'), '/home');
      expect(_r('/register', auth: true, from: '/register'), '/home');
      expect(_r('/register', auth: true, from: '/splash'), '/home');
      expect(_r('/register', auth: true), '/home');
    });

    test('onboarding unseen ignores offline from', () {
      expect(_r('/profile', seen: false, offline: true), '/');
    });
  });
}
