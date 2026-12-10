import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:spenticals/core/online/online_gateway.dart';
import 'package:spenticals/core/online/profile_export.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/local_db.dart';

const PinHasher fast = PinHasher(iterations: 1000);

/// A server that answers from a script.
class FakeGateway implements OnlineGateway {
  UserProfile user = const UserProfile(id: 'u-1', email: 'asha@example.com', fullName: 'Asha', emailVerified: true);
  Object? currentUserError;
  Object? uploadError;
  Map<String, Object?>? uploaded;
  int signOuts = 0;
  String? deletedWith;

  @override
  Future<String?> sendCode(String email) async => '123456';

  @override
  Future<CodeResult> verifyCode(String email, String code) async => CodeResult(user: user);

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String fullName,
    required String verificationToken,
  }) async =>
      user;

  @override
  Future<UserProfile> currentUser() async {
    if (currentUserError != null) throw currentUserError!;
    return user;
  }

  @override
  Future<void> upload(Map<String, Object?> data) async {
    if (uploadError != null) throw uploadError!;
    uploaded = data;
  }

  @override
  Future<void> deleteAccount(String password) async => deletedWith = password;

  @override
  Future<void> signOut() async => signOuts++;
}

void main() {
  late RegistryDatabase reg;
  late FakeGateway gateway;
  late ProviderContainer container;
  late DateTime now;
  late List<String> deleted;
  late List<AppDatabase> opened;

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Where an online profile keeps what it needs to open without a connection.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    reg = RegistryDatabase(NativeDatabase.memory());
    gateway = FakeGateway();
    now = DateTime(2026, 11, 15, 10);
    deleted = <String>[];
    opened = <AppDatabase>[];
    container = ProviderContainer(overrides: <Override>[
      buildDataSourceProvider.overrideWithValue(DataSource.local),
      profileRegistryProvider.overrideWith((ref) async => ProfileRegistry(reg, hasher: fast, clock: () => now)),
      onlineGatewayProvider.overrideWithValue((id) => gateway),
      localAuthControllerProvider.overrideWith((ref) => LocalAuthController(
            ref,
            clock: () => now,
            openDatabase: (id) async {
              final db = memoryDb();
              opened.add(db);
              return db;
            },
            deleteFiles: (id) async => deleted.add(id),
          )),
    ]);
  });

  tearDown(() async {
    await container.read(activeLocalSessionProvider.notifier).deactivate();
    container.dispose();
    await reg.close();
  });

  LocalAuthController auth() => container.read(localAuthControllerProvider);
  Future<ProfileRegistry> registry() => container.read(profileRegistryProvider.future);

  Future<LocalProfile> onlineProfile() async => (await registry())
      .create(displayName: 'Asha', pin: '2580', online: true, email: 'asha@example.com');

  group('which data source is used', () {
    test('an offline profile uses this phone, an online one the server', () async {
      expect(container.read(dataSourceProvider), DataSource.local);
      await auth().createOnline(profileId: 'p-1', name: 'Asha', pin: '2580', user: gateway.user);
      expect(container.read(dataSourceProvider), DataSource.remote);
      expect(container.read(profileAppProvider), isTrue, reason: 'still the profile app');
      await auth().lock();
      expect(container.read(dataSourceProvider), DataSource.local);
    });

    test('the session of an online profile is its account', () async {
      await auth().createOnline(profileId: 'p-1', name: 'Asha', pin: '2580', user: gateway.user);
      final user = await container.read(authSessionControllerProvider.future);
      expect(user?.email, 'asha@example.com');
      await container.read(authSessionControllerProvider.notifier).logout();
      expect(container.read(activeOnlineSessionProvider), isNull);
      expect(await container.read(authSessionControllerProvider.future), isNull);
    });

    test('each profile keeps its own tokens', () {
      expect(profileTokenPrefix(null), '');
      expect(profileTokenPrefix('a'), isNot(profileTokenPrefix('b')));
    });
  });

  group('creating an online profile', () {
    test('is saved as online with its email, and opens', () async {
      await auth().createOnline(profileId: 'p-1', name: 'Asha', pin: '2580', user: gateway.user);
      final p = (await (await registry()).list()).single;
      expect(p.online, isTrue);
      expect(p.email, 'asha@example.com');
      expect(p.id, 'p-1');
      expect(container.read(activeOnlineSessionProvider)?.profileId, 'p-1');
    });

    test('a bad name or PIN is reported before any email is sent', () async {
      await expectLater(auth().validateNew('Asha', '12'), throwsA(isA<ProfileException>()));
      await (await registry()).create(displayName: 'Asha', pin: '2580');
      await expectLater(auth().validateNew('asha', '2580'), throwsA(isA<ProfileException>()));
    });
  });

  group('unlocking an online profile', () {
    test('a wrong PIN never reaches the server', () async {
      final p = await onlineProfile();
      gateway.currentUserError = StateError('must not be called');
      await expectLater(auth().unlock(p, '0000'), throwsA(isA<ProfileException>()));
    });

    test('the right PIN opens the account', () async {
      final p = await onlineProfile();
      await auth().unlock(p, '2580');
      expect(container.read(activeOnlineSessionProvider)?.user.email, 'asha@example.com');
      expect(container.read(activeLocalSessionProvider), isNull);
    });

    test('no connection explains itself and opens nothing', () async {
      final p = await onlineProfile();
      gateway.currentUserError =
          DioException(requestOptions: RequestOptions(path: '/users/me'), type: DioExceptionType.connectionError);
      await expectLater(
          auth().unlock(p, '2580'),
          throwsA(isA<ProfileException>().having((e) => e.message, 'message', contains('internet'))));
      expect(container.read(activeOnlineSessionProvider), isNull);
    });

    test('once opened with a connection it also opens without one', () async {
      final p = await onlineProfile();
      await auth().unlock(p, '2580');
      await auth().lock();
      gateway.currentUserError =
          DioException(requestOptions: RequestOptions(path: '/users/me'), type: DioExceptionType.connectionError);

      await auth().unlock(p, '2580');
      expect(container.read(activeOnlineSessionProvider)?.user.email, 'asha@example.com');
      await auth().lock();
      await expectLater(auth().unlock(p, '0000'), throwsA(isA<ProfileException>()));
    });

    test('an ended server session asks for the email again', () async {
      final p = await onlineProfile();
      gateway.currentUserError = const SignInRequiredException();
      await expectLater(auth().unlock(p, '2580'), throwsA(isA<SignInRequiredException>()));
      expect(container.read(activeOnlineSessionProvider), isNull);
    });
  });

  group('going online', () {
    Future<LocalHarness> offlineWithData() async {
      final asha = await (await registry()).create(displayName: 'Asha', pin: '2580');
      await auth().unlock(asha, '2580');
      final db = opened.single;
      final group = await db.groupId();
      final h = await LocalHarness.createOn(db, group);
      await h.categories.create(group, name: 'Pets', type: CategoryType.expense);
      await h.transactions.create(group,
          type: CategoryType.expense,
          amountPaise: 12050,
          categoryId: h.sys('expense.groceries'),
          date: DateTime(2026, 11, 5),
          description: 'Rice');
      return h;
    }

    test('the upload carries own categories, plans and live entries in rupees', () async {
      final h = await offlineWithData();
      await h.transactions.create(h.group,
          type: CategoryType.income, amountPaise: 500000, categoryId: h.sys('income.salary'), date: DateTime(2026, 11, 1));
      final doomed = await h.transactions.create(h.group,
          type: CategoryType.expense, amountPaise: 100, categoryId: h.sys('expense.groceries'), date: DateTime(2026, 11, 6));
      await h.transactions.delete(h.group, doomed.id);

      final data = await exportProfile(h.db);

      final txns = data['transactions']! as List<Object?>;
      expect(txns, hasLength(2), reason: 'the deleted entry stays behind');
      expect((txns.first! as Map)['amount'], anyOf('120.50', '5000.00'));
      expect((data['categories']! as List<Object?>), hasLength(1));
      expect(((data['categories']! as List<Object?>).single! as Map)['name'], 'Pets');
      expect(countsOf(data).transactions, 2);
    });

    test('a confirmed upload turns the profile online and leaves a copy to delete later', () async {
      final h = await offlineWithData();
      await auth().upgradeToOnline(gateway.user);

      expect(gateway.uploaded, isNotNull);
      final p = (await (await registry()).list()).single;
      expect(p.online, isTrue);
      expect(p.email, 'asha@example.com');
      expect(p.upgradedAt, now);
      expect(container.read(activeLocalSessionProvider), isNull);
      expect(container.read(activeOnlineSessionProvider)?.profileId, p.id);
      expect(container.read(dataSourceProvider), DataSource.remote);
      expect(deleted, isEmpty, reason: 'the phone copy is kept at first');
      await h.close();
    });

    test('a failed upload leaves the profile offline and open', () async {
      final h = await offlineWithData();
      gateway.uploadError = DioException(requestOptions: RequestOptions(path: '/import'));

      await expectLater(auth().upgradeToOnline(gateway.user), throwsA(isA<DioException>()));

      expect((await (await registry()).list()).single.online, isFalse);
      expect(container.read(activeLocalSessionProvider), isNotNull);
      expect(container.read(activeOnlineSessionProvider), isNull);
      await h.close();
    });

    test('the phone copy is deleted after 30 days, not before', () async {
      await offlineWithData();
      await auth().upgradeToOnline(gateway.user);
      final id = (await (await registry()).list()).single.id;

      now = now.add(const Duration(days: 29));
      await auth().purgeUpgradedData();
      expect(deleted, isEmpty);

      now = now.add(const Duration(days: 2));
      await auth().purgeUpgradedData();
      expect(deleted, <String>[id]);
      expect((await (await registry()).list()).single.upgradedAt, isNull);
    });
  });

  group('leaving an online profile', () {
    test('removing it from the phone signs out and forgets it, the account stays', () async {
      final p = await onlineProfile();
      await auth().unlock(p, '2580');
      await auth().removeOnlineProfile('2580');

      expect(gateway.signOuts, 1);
      expect(gateway.deletedWith, isNull);
      expect(await (await registry()).list(), isEmpty);
      expect(deleted, <String>[p.id]);
      expect(container.read(activeOnlineSessionProvider), isNull);
    });

    test('deleting the account needs the PIN and sends the password', () async {
      final p = await onlineProfile();
      await auth().unlock(p, '2580');
      await expectLater(auth().deleteAccount('0000', 'secret-pw'), throwsA(isA<ProfileException>()));
      expect(gateway.deletedWith, isNull);

      await auth().deleteAccount('2580', 'secret-pw');
      expect(gateway.deletedWith, 'secret-pw');
      expect(await (await registry()).list(), isEmpty);
    });

    test('changing the PIN works for an online profile too', () async {
      final p = await onlineProfile();
      await auth().unlock(p, '2580');
      await auth().changePin('2580', '9999');
      await auth().lock();
      await auth().unlock((await (await registry()).list()).single, '9999');
      expect(container.read(activeOnlineSessionProvider), isNotNull);
    });
  });

  test('profiles made before this version are offline', () async {
    final p = await (await registry()).create(displayName: 'Old', pin: '2580');
    expect(p.online, isFalse);
    expect(p.email, isNull);
    expect(p.upgradedAt, isNull);
  });
}
