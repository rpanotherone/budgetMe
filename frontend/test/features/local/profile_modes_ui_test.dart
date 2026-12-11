import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:spenticals/core/online/online_gateway.dart';
import 'package:spenticals/features/local_profiles/presentation/pages/data_security_page.dart';
import 'package:spenticals/features/local_profiles/presentation/pages/go_online_page.dart';
import 'package:spenticals/features/local_profiles/presentation/pages/profile_picker_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/local_db.dart';
import 'profile_modes_test.dart' show FakeGateway;

const PinHasher fast = PinHasher(iterations: 1000);

void main() {
  late RegistryDatabase reg;
  late FakeGateway gateway;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    reg = RegistryDatabase(NativeDatabase.memory());
    gateway = FakeGateway();
  });

  tearDown(() async => reg.close());

  Future<ProviderContainer> pump(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        buildDataSourceProvider.overrideWithValue(DataSource.local),
        profileRegistryProvider.overrideWith((ref) async => ProfileRegistry(reg, hasher: fast)),
        onlineGatewayProvider.overrideWithValue((id) => gateway),
        localAuthControllerProvider.overrideWith((ref) =>
            LocalAuthController(ref, openDatabase: (id) async => memoryDb())),
      ],
      child: MaterialApp(home: page),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 1000)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> fillNewProfile(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).at(0), 'Asha');
    await tester.enterText(find.byType(TextField).at(1), '2580');
    await tester.enterText(find.byType(TextField).at(2), '2580');
  }

  group('creating a profile', () {
    testWidgets('asks only for Offline or Online first', (tester) async {
      await pump(tester, const ProfilePickerPage());
      expect(find.text('Offline'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);
      expect(find.byType(TextField), findsNothing, reason: 'no form before the choice');

      await tester.tap(find.text('Offline'));
      await tester.pump();
      expect(find.byType(TextField), findsNWidgets(3));

      await tester.tap(find.text('Back'));
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('Offline creates a profile on this phone without asking for an email', (tester) async {
      final c = await pump(tester, const ProfilePickerPage());
      await tester.tap(find.text('Offline'));
      await tester.pump();
      await fillNewProfile(tester);
      await tester.tap(find.text('Create profile'));
      await settle(tester);

      expect(c.read(activeLocalSessionProvider)?.identity.userName, 'Asha');
      expect(find.text('Email address'), findsNothing);
    });

    testWidgets('Online signs in by email first, then asks for the PIN and creates the profile', (tester) async {
      final c = await pump(tester, const ProfilePickerPage());
      await tester.tap(find.text('Online'));
      await tester.pumpAndSettle();

      expect(find.text('Email address'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget, reason: 'no name or PIN yet');
      expect(await tester.runAsync(() async => (await ProfileRegistry(reg).list()).length), 0,
          reason: 'nothing is saved before the email is verified');

      await tester.enterText(find.byType(TextField).first, 'not-an-email');
      await tester.tap(find.text('Send code'));
      await settle(tester);
      expect(find.text('Enter a valid email address.'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'asha@example.com');
      await tester.tap(find.text('Send code'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.text('Confirm code'), findsOneWidget);

      await tester.tap(find.text('Confirm code'));
      await settle(tester);
      await tester.pumpAndSettle();

      expect(find.text('Finish'), findsOneWidget);
      await fillNewProfile(tester);
      await tester.tap(find.text('Finish'));
      await settle(tester);

      final profiles = await tester.runAsync(() async => ProfileRegistry(reg).list());
      expect(gateway.signOuts, 0);
      expect(profiles!.single.online, isTrue);
      expect(profiles.single.email, 'asha@example.com');
      expect(c.read(activeOnlineSessionProvider)?.user.email, 'asha@example.com');
      expect(c.read(dataSourceProvider), DataSource.remote);
    });

    testWidgets('leaving before the PIN is set signs the new account out', (tester) async {
      await pump(tester, const ProfilePickerPage());
      await tester.tap(find.text('Online'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'asha@example.com');
      await tester.tap(find.text('Send code'));
      await settle(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm code'));
      await settle(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Back'));
      await tester.pump();

      expect(gateway.signOuts, 1);
      expect(find.text('Offline'), findsOneWidget);
      expect(await tester.runAsync(() async => (await ProfileRegistry(reg).list()).length), 0);
    });

    testWidgets('a profile whose server session ended is signed in again with its own email', (tester) async {
      await tester.runAsync(() => ProfileRegistry(reg, hasher: fast)
          .create(displayName: 'Asha', pin: '2580', online: true, email: 'asha@example.com'));
      gateway.currentUserError = const SignInRequiredException();
      final c = await pump(tester, const ProfilePickerPage());
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      expect(find.text('Online · asha@example.com'), findsOneWidget);

      await tester.tap(find.text('Asha'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '2580');
      await tester.tap(find.text('Unlock'));
      await settle(tester);
      await tester.pumpAndSettle();

      expect(find.text('Sign in again'), findsOneWidget);
      expect(find.text('Send code'), findsOneWidget);
      gateway.currentUserError = null;
      await tester.tap(find.text('Send code'));
      await settle(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm code'));
      await settle(tester);
      expect(c.read(activeOnlineSessionProvider)?.user.email, 'asha@example.com');
    });
  });

  group('going online', () {
    Future<ProviderContainer> openUpgrade(WidgetTester tester) async {
      final asha = await tester.runAsync(
          () => ProfileRegistry(reg, hasher: fast).create(displayName: 'Asha', pin: '2580'));
      final c = ProviderContainer(overrides: <Override>[
        buildDataSourceProvider.overrideWithValue(DataSource.local),
        profileRegistryProvider.overrideWith((ref) async => ProfileRegistry(reg, hasher: fast)),
        onlineGatewayProvider.overrideWithValue((id) => gateway),
        localAuthControllerProvider.overrideWith((ref) =>
            LocalAuthController(ref, openDatabase: (id) async => memoryDb())),
      ]);
      addTearDown(c.dispose);
      // The page reads the open profile when it starts, so unlock it first.
      await tester.runAsync(() => c.read(localAuthControllerProvider).unlock(asha!, '2580'));
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(UncontrolledProviderScope(
          container: c, child: const MaterialApp(home: GoOnlinePage())));
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('PIN, email code, a summary to confirm, then the profile is online', (tester) async {
      final c = await openUpgrade(tester);

      await tester.enterText(find.byType(TextField).last, '0000');
      await tester.tap(find.text('Continue'));
      await settle(tester);
      expect(find.text('Wrong PIN'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, '2580');
      await tester.tap(find.text('Continue'));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.text('Send code'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'asha@example.com');
      await tester.tap(find.text('Send code'));
      await settle(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm code'));
      await settle(tester);
      await tester.pumpAndSettle();

      expect(find.text('Upload to asha@example.com?'), findsOneWidget);
      expect(find.textContaining('0 transactions'), findsOneWidget);
      expect(gateway.uploaded, isNull, reason: 'nothing is sent before the person confirms');

      await tester.tap(find.text('Upload and go online'));
      await settle(tester);
      expect(gateway.uploaded, isNotNull);
      expect(c.read(activeOnlineSessionProvider)?.user.email, 'asha@example.com');
    });

    testWidgets('leaving half way signs the profile out again', (tester) async {
      await openUpgrade(tester);
      await tester.enterText(find.byType(TextField).last, '2580');
      await tester.tap(find.text('Continue'));
      await settle(tester);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'asha@example.com');
      await tester.tap(find.text('Send code'));
      await settle(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm code'));
      await settle(tester);
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox());
      expect(gateway.signOuts, 1);
      expect(gateway.uploaded, isNull);
    });
  });

  group('account and security of an online profile', () {
    testWidgets('offers removing it and deleting the account, not backup or restore', (tester) async {
      final p = await tester.runAsync(() => ProfileRegistry(reg, hasher: fast)
          .create(displayName: 'Asha', pin: '2580', online: true, email: 'asha@example.com'));
      final c = await pump(tester, const DataSecurityPage());
      await tester.runAsync(() => c.read(localAuthControllerProvider).unlock(p!, '2580'));
      await tester.pumpAndSettle();

      expect(find.text('Account & security'), findsOneWidget);
      expect(find.text('Remove from this phone'), findsOneWidget);
      expect(find.text('Delete account'), findsOneWidget);
      expect(find.text('Back up now'), findsNothing);
      expect(find.text('Restore from a backup'), findsNothing);
      expect(find.text('Change PIN'), findsOneWidget);
    });
  });
}
