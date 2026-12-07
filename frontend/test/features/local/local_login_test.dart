import 'package:spenticals/app/router.dart';
import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';

const PinHasher fast = PinHasher(iterations: 1000);

void main() {
  group('resolveRedirect in local mode', () {
    String? go(String location, {required bool signedIn}) => resolveRedirect(
          location: location,
          sessionLoading: false,
          authenticated: signedIn,
          onboardingSeen: false,
          localMode: true,
        );

    test('signed out: everything goes to the profile picker', () {
      expect(go('/home', signedIn: false), profilesPath);
      expect(go('/splash', signedIn: false), profilesPath);
      expect(go('/register', signedIn: false), profilesPath);
      expect(go(profilesPath, signedIn: false), isNull);
    });

    test('signed in: picker, splash and onboarding lead home, other pages stay', () {
      expect(go(profilesPath, signedIn: true), '/home');
      expect(go('/splash', signedIn: true), '/home');
      expect(go('/', signedIn: true), '/home');
      expect(go('/budget-plan', signedIn: true), isNull);
    });
  });

  group('local login', () {
    late RegistryDatabase reg;
    late ProviderContainer container;
    late DateTime now;

    setUp(() {
      reg = RegistryDatabase(NativeDatabase.memory());
      now = DateTime(2026, 11, 15, 10);
      container = ProviderContainer(overrides: <Override>[
        dataSourceProvider.overrideWithValue(DataSource.local),
        profileRegistryProvider
            .overrideWith((ref) async => ProfileRegistry(reg, hasher: fast)),
        localAuthControllerProvider.overrideWith((ref) => LocalAuthController(
              ref,
              clock: () => now,
              openDatabase: (id) async => memoryDb(),
            )),
      ]);
    });

    tearDown(() async {
      await container.read(activeLocalSessionProvider.notifier).deactivate();
      container.dispose();
      await reg.close();
    });

    Future<LocalProfile> create() async {
      final registry = await container.read(profileRegistryProvider.future);
      return registry.create(displayName: 'Asha', pin: '2580');
    }

    test('right PIN unlocks, shows the user and one personal group', () async {
      final asha = await create();
      await container.read(localAuthControllerProvider).unlock(asha, '2580');
      expect(container.read(activeLocalSessionProvider), isNotNull);

      final user = await container.read(authSessionControllerProvider.future);
      expect(user?.fullName, 'Asha');

      final groups = await container.read(groupsRepositoryProvider).list();
      expect(groups, hasLength(1));
      expect(groups.single.isPersonal, isTrue);
      expect(groups.single.myRole.canWrite, isTrue);
      final current = await container.read(currentGroupProvider.future);
      expect(current.id, groups.single.id);
      await expectLater(
          container.read(groupsRepositoryProvider).get('other-id'),
          throwsA(isA<GroupNotFoundFailure>()));
    });

    test('createAndUnlock makes the profile and signs in', () async {
      await container
          .read(localAuthControllerProvider)
          .createAndUnlock('Ravi', '1234');
      expect(container.read(activeLocalSessionProvider)?.identity.userName,
          'Ravi');
    });

    test('wrong PIN is refused, five wrong PINs lock the profile', () async {
      final asha = await create();
      final auth = container.read(localAuthControllerProvider);
      for (var i = 1; i < LocalAuthController.freeAttempts; i++) {
        await expectLater(auth.unlock(asha, '0000'),
            throwsA(isA<ProfileException>()));
      }
      await expectLater(
          auth.unlock(asha, '0000'), throwsA(isA<PinLockedException>()));
      // Even the right PIN is refused while locked.
      await expectLater(
          auth.unlock(asha, '2580'), throwsA(isA<PinLockedException>()));
      expect(container.read(activeLocalSessionProvider), isNull);
      // After the wait it works again.
      now = now.add(const Duration(seconds: 31));
      await auth.unlock(asha, '2580');
      expect(container.read(activeLocalSessionProvider), isNotNull);
    });

    test('sign out closes the session', () async {
      final asha = await create();
      await container.read(localAuthControllerProvider).unlock(asha, '2580');
      await container.read(authSessionControllerProvider.notifier).logout();
      expect(container.read(activeLocalSessionProvider), isNull);
      expect(await container.read(authSessionControllerProvider.future), isNull);
    });
  });
}
