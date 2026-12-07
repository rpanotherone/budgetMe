import 'package:spenticals/app/router.dart';
import 'package:flutter_test/flutter_test.dart';

const _public = <String>['/', '/register', '/otp', '/forgot-password'];
const _protected = <String>[
  '/profile',
  '/home',
  '/budget-plan',
  '/add-expense',
  '/transactions',
  '/sync-status',
  '/notifications',
  '/investments',
  '/loans',
  '/groups',
  '/groups/new',
  '/groups/join',
  '/groups/0b6a8f6e-52c1-4d4e-9d58-3d1b8f2f7a10',
  '/groups/0b6a8f6e-52c1-4d4e-9d58-3d1b8f2f7a10/members',
  '/group-split',
  '/categories',
  '/reports',
  '/export',
  '/categories/sys-groceries/edit',
  '/icon-manager',
  '/does-not-exist',
  '/home/extra',
];

String? _r(
  String loc, {
  required bool loading,
  required bool auth,
  required bool seen,
}) =>
    resolveRedirect(
      location: loc,
      sessionLoading: loading,
      authenticated: auth,
      onboardingSeen: seen,
    );

void main() {
  for (final seen in <bool>[true, false]) {
    final entry = seen ? '/register' : '/';
    group('onboardingSeen=$seen', () {
      test('signed out: public stay, others (incl. unknown) -> $entry', () {
        for (final p in _public) {
          expect(_r(p, loading: false, auth: false, seen: seen), isNull,
              reason: p);
        }
        for (final p in _protected) {
          expect(_r(p, loading: false, auth: false, seen: seen), entry,
              reason: p);
        }
        expect(_r('/splash', loading: false, auth: false, seen: seen), entry);
      });
      test('signed in: public -> /home, protected stay, splash -> /home', () {
        for (final p in _public) {
          expect(_r(p, loading: false, auth: true, seen: seen), '/home',
              reason: p);
        }
        for (final p in _protected) {
          expect(_r(p, loading: false, auth: true, seen: seen), isNull,
              reason: p);
        }
        expect(_r('/splash', loading: false, auth: true, seen: seen), '/home');
      });
      test('loading: every route is held on splash', () {
        for (final auth in <bool>[true, false]) {
          for (final p in <String>[..._public, ..._protected]) {
            expect(_r(p, loading: true, auth: auth, seen: seen), '/splash',
                reason: p);
          }
          expect(_r('/splash', loading: true, auth: auth, seen: seen), isNull);
        }
      });
    });
  }
}
