import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// A profile as the UI sees it (no hash).
class LocalProfile {
  const LocalProfile({
    required this.id,
    required this.displayName,
    this.avatar,
    required this.createdAt,
    this.online = false,
    this.email,
    this.upgradedAt,
  });

  final String id;
  final String displayName;
  final String? avatar;
  final DateTime createdAt;

  /// True: the data lives on the server and the profile needs internet.
  final bool online;
  final String? email;

  /// Set when an offline profile was upgraded and its old data file is still on the phone.
  final DateTime? upgradedAt;

  LocalIdentity get identity => LocalIdentity(userId: id, userName: displayName);
}

class ProfileException implements Exception {
  const ProfileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Creates, lists and authenticates local profiles. Each profile owns one database file, so a PIN only guards the
/// app; isolation between profiles is the separate file.
class ProfileRegistry {
  ProfileRegistry(this._db, {this.hasher = const PinHasher(), DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final RegistryDatabase _db;
  final PinHasher hasher;
  final DateTime Function() _clock;

  LocalProfile _toProfile(ProfileRecord r) => LocalProfile(
        id: r.id,
        displayName: r.displayName,
        avatar: r.avatar,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r.createdAt),
        online: r.online,
        email: r.email,
        upgradedAt: r.upgradedAt == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(r.upgradedAt!),
      );

  Future<List<LocalProfile>> list() async {
    final rows = await (_db.select(_db.profiles)
          ..orderBy(<OrderClauseGenerator<$ProfilesTable>>[(p) => OrderingTerm.asc(p.createdAt)]))
        .get();
    return <LocalProfile>[for (final r in rows) _toProfile(r)];
  }

  /// The checks [create] makes, without creating: used before asking for an email, so a bad name or PIN is
  /// reported at once. Returns the normalised name.
  Future<String> validateNew({required String displayName, required String pin}) async {
    final String name;
    try {
      name = normalizeName(displayName, 'name');
    } on FormatException catch (e) {
      throw ProfileException(e.message);
    }
    final bad = PinHasher.validate(pin);
    if (bad != null) throw ProfileException(bad);
    final existing = await list();
    if (existing.any((p) => p.displayName.toLowerCase() == name.toLowerCase())) {
      throw ProfileException("A profile named '$name' already exists");
    }
    return name;
  }

  Future<LocalProfile> create({
    required String displayName,
    required String pin,
    String? avatar,
    String? id,
    bool online = false,
    String? email,
  }) async {
    final name = await validateNew(displayName: displayName, pin: pin);
    id ??= const Uuid().v4();
    final now = _clock().millisecondsSinceEpoch;
    await _db.into(_db.profiles).insert(ProfilesCompanion.insert(
          id: id,
          displayName: name,
          pinHash: await hasher.hash(pin),
          avatar: Value<String?>(avatar),
          createdAt: now,
          online: Value<bool>(online),
          email: Value<String?>(email),
        ));
    return _toProfile((await _record(id))!);
  }

  /// Turns an offline profile into an online one after its data was uploaded.
  Future<LocalProfile> markUpgraded(String profileId, String email) async {
    await (_db.update(_db.profiles)..where((p) => p.id.equals(profileId))).write(ProfilesCompanion(
        online: const Value<bool>(true),
        email: Value<String?>(email),
        upgradedAt: Value<int?>(_clock().millisecondsSinceEpoch)));
    return _toProfile((await _record(profileId))!);
  }

  /// The old data file of an upgraded profile is gone.
  Future<void> clearUpgraded(String profileId) =>
      (_db.update(_db.profiles)..where((p) => p.id.equals(profileId)))
          .write(const ProfilesCompanion(upgradedAt: Value<int?>(null)));

  Future<ProfileRecord?> _record(String id) =>
      (_db.select(_db.profiles)..where((p) => p.id.equals(id))).getSingleOrNull();

  /// True when [pin] is the profile's PIN. Unknown profile: false.
  Future<bool> verifyPin(String profileId, String pin) async {
    final r = await _record(profileId);
    if (r == null) return false;
    final ok = await hasher.verify(pin, r.pinHash);
    if (ok) {
      await (_db.update(_db.profiles)..where((p) => p.id.equals(profileId))).write(
          ProfilesCompanion(lastOpenedAt: Value<int?>(_clock().millisecondsSinceEpoch)));
    }
    return ok;
  }

  Future<void> changePin(String profileId, String oldPin, String newPin) async {
    final bad = PinHasher.validate(newPin);
    if (bad != null) throw ProfileException(bad);
    if (!await verifyPin(profileId, oldPin)) throw const ProfileException('Wrong PIN');
    await (_db.update(_db.profiles)..where((p) => p.id.equals(profileId)))
        .write(ProfilesCompanion(pinHash: Value<String>(await hasher.hash(newPin))));
  }

  /// The stored hash text of a profile (tests check it is not the PIN).
  Future<String?> storedHash(String profileId) async => (await _record(profileId))?.pinHash;

  /// Removes the registry row. The caller deletes the profile's database file.
  Future<void> remove(String profileId) =>
      (_db.delete(_db.profiles)..where((p) => p.id.equals(profileId))).go();
}
