import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:spenticals/core/security/biometric_vault.dart';
import 'package:spenticals/features/local_profiles/presentation/pages/data_security_page.dart';
import 'package:spenticals/features/local_profiles/presentation/pages/profile_picker_page.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';
import 'biometric_test.dart' show FakeBiometric;

const PinHasher fast = PinHasher(iterations: 1000);

void main() {
  late RegistryDatabase reg;
  late FakeBiometric bio;
  late MemoryBiometricVault vault;

  setUp(() {
    reg = RegistryDatabase(NativeDatabase.memory());
    bio = FakeBiometric();
    vault = MemoryBiometricVault();
  });

  tearDown(() async => reg.close());

  Future<ProviderContainer> pump(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: <Override>[
        dataSourceProvider.overrideWithValue(DataSource.local),
        profileRegistryProvider
            .overrideWith((ref) async => ProfileRegistry(reg, hasher: fast)),
        localAuthControllerProvider.overrideWith((ref) => LocalAuthController(
              ref,
              openDatabase: (id) async => memoryDb(),
              biometric: bio,
              biometricVault: vault,
            )),
      ],
      child: MaterialApp(home: page),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  }

  Future<LocalProfile> makeAsha({bool biometric = false}) async {
    final asha = await ProfileRegistry(reg, hasher: fast)
        .create(displayName: 'Asha', pin: '2580');
    if (biometric) await vault.save(asha.id, '2580');
    return asha;
  }

  group('unlock screen', () {
    testWidgets('prompts automatically and signs in on a match', (tester) async {
      await tester.runAsync(() => makeAsha(biometric: true));
      final c = await pump(tester, const ProfilePickerPage());
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Asha'));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 100)); // busy spinner never settles: the router would leave the page
      expect(bio.prompts, 1);
      expect(c.read(activeLocalSessionProvider)?.identity.userName, 'Asha');
    });

    testWidgets('after a cancelled prompt the PIN field and a retry button remain', (tester) async {
      bio.matches = false;
      await tester.runAsync(() => makeAsha(biometric: true));
      final c = await pump(tester, const ProfilePickerPage());
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Asha'));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      expect(c.read(activeLocalSessionProvider), isNull);
      expect(find.text('Use biometrics'), findsOneWidget);
      expect(find.text('Unlock'), findsOneWidget);

      bio.matches = true; // try again with the button
      await tester.tap(find.text('Use biometrics'));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(c.read(activeLocalSessionProvider)?.identity.userName, 'Asha');
    });

    testWidgets('no biometric button or prompt when it was never turned on', (tester) async {
      await tester.runAsync(() => makeAsha());
      await pump(tester, const ProfilePickerPage());
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Asha'));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('Use biometrics'), findsNothing);
      expect(bio.prompts, 0);
    });
  });

  group('settings', () {
    Future<ProviderContainer> openSettings(WidgetTester tester) async {
      final asha = await tester.runAsync(() => makeAsha());
      final c = await pump(tester, const DataSecurityPage());
      await tester.runAsync(() => c.read(localAuthControllerProvider).unlock(asha!, '2580'));
      return c;
    }

    testWidgets('the switch is hidden on a device without biometrics', (tester) async {
      bio.available = false;
      await openSettings(tester);
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('Unlock with biometrics'), findsNothing);
    });

    testWidgets('turning it on asks for the PIN, then stores it', (tester) async {
      final c = await openSettings(tester);
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('Unlock with biometrics'), findsOneWidget);

      await tester.tap(find.text('Unlock with biometrics'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '2580');
      await tester.tap(find.text('Continue'));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();

      final id = c.read(activeLocalSessionProvider)!.identity.userId;
      expect(await tester.runAsync(() => vault.has(id)), isTrue);
      expect(find.text('Biometric unlock is on.'), findsOneWidget);
    });

    testWidgets('a PIN prompt accepts biometrics once they are on', (tester) async {
      final c = await openSettings(tester);
      final id = c.read(activeLocalSessionProvider)!.identity.userId;
      await tester.runAsync(() => vault.save(id, '2580'));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Change PIN'));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Show PIN'), findsNWidgets(3));
      expect(find.text('Use biometrics'), findsOneWidget); // for the current PIN only

      await tester.tap(find.text('Use biometrics'));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(bio.prompts, 1);
      expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, '2580');
    });
  });
}
