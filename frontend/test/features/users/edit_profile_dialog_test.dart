import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:spenticals/features/users/presentation/pages/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _user = UserProfile(
  id: '1',
  email: 'ada@example.com',
  fullName: 'Ada Lovelace',
  phone: '+911234567890',
);

class _Session extends AuthSessionController {
  String? savedName;

  @override
  Future<UserProfile?> build() async => _user;

  @override
  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? preferredCurrency,
    String? locale,
  }) async {
    savedName = fullName;
    state = AsyncData<UserProfile?>(UserProfile(
      id: _user.id,
      email: _user.email,
      fullName: fullName,
      phone: phone,
    ));
  }
}

void main() {
  testWidgets('edit profile dialog: edit + save throws no exception',
      (tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = _Session();
    await tester.pumpWidget(ProviderScope(
      overrides: [authSessionControllerProvider.overrideWith(() => session)],
      child: const MaterialApp(home: ProfilePage()),
    ));
    await tester.pumpAndSettle();
    while (tester.takeException() != null) {} // Ahem-font overflow noise

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Ada King');
    await tester.tap(find.text('Save'));
    // closing animation still builds the dialog: this used to throw
    // "A TextEditingController was used after being disposed"
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(session.savedName, 'Ada King');
    expect(find.text('Edit profile'), findsNothing);
  });

  testWidgets('cancel closes the dialog without exceptions', (tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authSessionControllerProvider.overrideWith(() => _Session()),
      ],
      child: const MaterialApp(home: ProfilePage()),
    ));
    await tester.pumpAndSettle();
    while (tester.takeException() != null) {}
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
