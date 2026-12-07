import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:spenticals/core/security/biometric_service.dart';
import 'package:spenticals/core/security/biometric_vault.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';

const PinHasher fast = PinHasher(iterations: 1000);

class FakeBiometric implements BiometricService {
  bool available = true;
  bool matches = true;
  int prompts = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return matches;
  }
}

void main() {
  late RegistryDatabase reg;
  late ProviderContainer container;
  late FakeBiometric bio;
  late MemoryBiometricVault vault;
  late DateTime now;

  setUp(() {
    reg = RegistryDatabase(NativeDatabase.memory());
    bio = FakeBiometric();
    vault = MemoryBiometricVault();
    now = DateTime(2026, 12, 7, 10);
    container = ProviderContainer(overrides: <Override>[
      dataSourceProvider.overrideWithValue(DataSource.local),
      profileRegistryProvider
          .overrideWith((ref) async => ProfileRegistry(reg, hasher: fast)),
      localAuthControllerProvider.overrideWith((ref) => LocalAuthController(
            ref,
            clock: () => now,
            openDatabase: (id) async => memoryDb(),
            deleteFiles: (_) async {},
            biometric: bio,
            biometricVault: vault,
          )),
    ]);
  });

  tearDown(() async {
    await container.read(activeLocalSessionProvider.notifier).deactivate();
    container.dispose();
    await reg.close();
  });

  LocalAuthController auth() => container.read(localAuthControllerProvider);

  Future<LocalProfile> signedInAsha() async {
    final registry = await container.read(profileRegistryProvider.future);
    final asha = await registry.create(displayName: 'Asha', pin: '2580');
    await auth().unlock(asha, '2580');
    return asha;
  }

  Future<void> lock() => auth().lock();

  group('turning it on', () {
    test('needs the right PIN and one successful biometric prompt', () async {
      final asha = await signedInAsha();
      await expectLater(
          auth().enableBiometric('0000'), throwsA(isA<ProfileException>()));
      expect(await vault.has(asha.id), isFalse);
      expect(bio.prompts, 0, reason: 'a wrong PIN must not even reach the prompt');

      expect(await auth().enableBiometric('2580'), isTrue);
      expect(await vault.has(asha.id), isTrue);
      expect(await auth().biometricEnabledFor(asha.id), isTrue);
    });

    test('a cancelled or failed prompt stores nothing', () async {
      final asha = await signedInAsha();
      bio.matches = false;
      expect(await auth().enableBiometric('2580'), isFalse);
      expect(await vault.has(asha.id), isFalse);
    });

    test('is refused on a device without enrolled biometrics', () async {
      final asha = await signedInAsha();
      bio.available = false;
      expect(await auth().biometricSupported(), isFalse);
      await expectLater(
          auth().enableBiometric('2580'), throwsA(isA<ProfileException>()));
      expect(await vault.has(asha.id), isFalse);
    });

    test('can be turned off again', () async {
      final asha = await signedInAsha();
      await auth().enableBiometric('2580');
      await auth().disableBiometric();
      expect(await auth().biometricEnabledFor(asha.id), isFalse);
    });
  });

  group('unlocking', () {
    test('a successful prompt opens the profile', () async {
      final asha = await signedInAsha();
      await auth().enableBiometric('2580');
      await lock();
      expect(container.read(activeLocalSessionProvider), isNull);

      expect(await auth().unlockWithBiometric(asha), isTrue);
      expect(container.read(activeLocalSessionProvider)?.identity.userName, 'Asha');
    });

    test('a cancelled prompt leaves it locked (the PIN field takes over)', () async {
      final asha = await signedInAsha();
      await auth().enableBiometric('2580');
      await lock();
      bio.matches = false;
      expect(await auth().unlockWithBiometric(asha), isFalse);
      expect(container.read(activeLocalSessionProvider), isNull);
    });

    test('does nothing when it was never turned on', () async {
      final asha = await signedInAsha();
      await lock();
      expect(await auth().unlockWithBiometric(asha), isFalse);
      expect(bio.prompts, 0);
    });

    test('cannot bypass the wrong-PIN lockout', () async {
      final asha = await signedInAsha();
      await auth().enableBiometric('2580');
      await lock();
      for (var i = 0; i < LocalAuthController.freeAttempts; i++) {
        try {
          await auth().unlock(asha, '0000');
        } catch (_) {}
      }
      await expectLater(
          auth().unlockWithBiometric(asha), throwsA(isA<PinLockedException>()));
      expect(container.read(activeLocalSessionProvider), isNull);
      now = now.add(const Duration(minutes: 20)); // lockout over
      expect(await auth().unlockWithBiometric(asha), isTrue);
    });

    test('a PIN changed behind its back switches biometrics off and asks for the PIN', () async {
      final asha = await signedInAsha();
      await auth().enableBiometric('2580');
      await lock();
      final registry = await container.read(profileRegistryProvider.future);
      await registry.changePin(asha.id, '2580', '9999'); // e.g. a restore: the vault still holds 2580

      await expectLater(
          auth().unlockWithBiometric(asha), throwsA(isA<ProfileException>()));
      expect(await vault.has(asha.id), isFalse);
      await auth().unlock(asha, '9999'); // the PIN still works
    });
  });

  group('keeping it in step', () {
    test('changing the PIN in the app keeps biometric unlock working', () async {
      final asha = await signedInAsha();
      await auth().enableBiometric('2580');
      await auth().changePin('2580', '7777');
      expect(await vault.read(asha.id), '7777');
      await lock();
      expect(await auth().unlockWithBiometric(asha), isTrue);
    });

    test('deleting the profile removes the stored PIN', () async {
      final asha = await signedInAsha();
      await auth().enableBiometric('2580');
      await auth().deleteProfile('2580');
      expect(await vault.has(asha.id), isFalse);
    });
  });
}
