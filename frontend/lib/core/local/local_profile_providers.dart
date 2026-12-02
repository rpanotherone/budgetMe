import 'package:budgetme/core/local/db/app_database.dart';
import 'package:budgetme/core/local/local_providers.dart';
import 'package:budgetme/core/local/profiles/open_database.dart';
import 'package:budgetme/core/local/profiles/profile_registry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The registry of local profiles (opened lazily; tests override it with an in-memory registry).
final FutureProvider<ProfileRegistry> profileRegistryProvider =
    FutureProvider<ProfileRegistry>((ref) async {
  final db = await openRegistryDatabase();
  ref.onDispose(db.close);
  return ProfileRegistry(db);
});

/// The profiles shown on the picker.
final AutoDisposeFutureProvider<List<LocalProfile>> localProfilesProvider =
    FutureProvider.autoDispose<List<LocalProfile>>((ref) async {
  final registry = await ref.watch(profileRegistryProvider.future);
  return registry.list();
});

/// Thrown by [LocalAuthController.unlock] when too many wrong PINs were entered.
class PinLockedException implements Exception {
  const PinLockedException(this.retryAfter);

  final Duration retryAfter;

  @override
  String toString() =>
      'Too many wrong PINs. Try again in ${retryAfter.inSeconds + 1} seconds.';
}

/// Unlocks, creates and locks local profiles. Failed PINs are counted per profile in memory: after
/// [freeAttempts] wrong tries the profile locks for 30 s, doubling each further failure (max 15 min).
class LocalAuthController {
  LocalAuthController(
    this._ref, {
    DateTime Function()? clock,
    Future<AppDatabase> Function(String profileId)? openDatabase,
  })  : _clock = clock ?? DateTime.now,
        _open = openDatabase ?? openProfileDatabase;

  static const int freeAttempts = 5;

  final Ref _ref;
  final DateTime Function() _clock;
  final Future<AppDatabase> Function(String profileId) _open;
  final Map<String, int> _failures = <String, int>{};
  final Map<String, DateTime> _lockedUntil = <String, DateTime>{};

  Future<ProfileRegistry> get _registry =>
      _ref.read(profileRegistryProvider.future);

  /// Returns normally when unlocked; throws [PinLockedException] while locked and [ProfileException] on a wrong PIN.
  Future<void> unlock(LocalProfile profile, String pin) async {
    final until = _lockedUntil[profile.id];
    final now = _clock();
    if (until != null && until.isAfter(now)) {
      throw PinLockedException(until.difference(now));
    }
    final registry = await _registry;
    if (!await registry.verifyPin(profile.id, pin)) {
      final n = (_failures[profile.id] ?? 0) + 1;
      _failures[profile.id] = n;
      if (n >= freeAttempts) {
        final secs = (30 << (n - freeAttempts).clamp(0, 5)).clamp(30, 900);
        _lockedUntil[profile.id] = now.add(Duration(seconds: secs));
        throw PinLockedException(Duration(seconds: secs));
      }
      throw const ProfileException('Wrong PIN');
    }
    _failures.remove(profile.id);
    _lockedUntil.remove(profile.id);
    final db = await _open(profile.id);
    _ref.read(activeLocalSessionProvider.notifier).activate(
        LocalSession(identity: profile.identity, database: db));
  }

  /// Creates a profile and signs straight into it.
  Future<void> createAndUnlock(String name, String pin) async {
    final registry = await _registry;
    final profile = await registry.create(displayName: name, pin: pin);
    await unlock(profile, pin);
  }

  Future<void> lock() => _ref.read(activeLocalSessionProvider.notifier).deactivate();
}

final Provider<LocalAuthController> localAuthControllerProvider =
    Provider<LocalAuthController>(LocalAuthController.new);
