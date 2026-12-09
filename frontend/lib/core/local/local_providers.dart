import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/budgets/data/local_plans_repository.dart';
import 'package:spenticals/features/categories/data/local_categories_repository.dart';
import 'package:spenticals/features/home/data/local_dashboard_repository.dart';
import 'package:spenticals/features/loans/data/local_loans_repository.dart';
import 'package:spenticals/features/recurring/data/local_recurring_repository.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the app's data comes from.
enum DataSource {
  /// The on-device SQLite database of the active local profile (MVP alpha, no server).
  local,

  /// The Spring backend over HTTP (current default).
  remote;

  static DataSource parse(String raw) =>
      raw.trim().toLowerCase() == 'local' ? DataSource.local : DataSource.remote;
}

/// Build-time switch. `local`: the phone app, with profiles that are each offline or online. `remote`: server
/// account only (web and development). Release phone builds default to `local`, everything else to `remote`.
const String _dataSourceDefine = String.fromEnvironment('DATA_SOURCE');

final Provider<DataSource> buildDataSourceProvider = Provider<DataSource>((ref) {
  if (_dataSourceDefine.isNotEmpty) return DataSource.parse(_dataSourceDefine);
  return kReleaseMode && !kIsWeb ? DataSource.local : DataSource.remote;
});

/// The unlocked online profile: which one, and the account it is signed in to.
class OnlineSession {
  const OnlineSession({required this.profileId, required this.user});

  final String profileId;
  final UserProfile user;
}

class ActiveOnlineSession extends Notifier<OnlineSession?> {
  @override
  OnlineSession? build() => null;

  void activate(OnlineSession session) => state = session;

  void deactivate() => state = null;
}

final NotifierProvider<ActiveOnlineSession, OnlineSession?> activeOnlineSessionProvider =
    NotifierProvider<ActiveOnlineSession, OnlineSession?>(ActiveOnlineSession.new);

/// Selects the repositories (this phone or the server). Follows the unlocked profile; tests override it.
final Provider<DataSource> dataSourceProvider = Provider<DataSource>((ref) =>
    ref.watch(activeOnlineSessionProvider) != null
        ? DataSource.remote
        : ref.watch(buildDataSourceProvider));

/// True in the app that starts at the profile picker (whatever kind of profile is open).
final Provider<bool> profileAppProvider = Provider<bool>((ref) =>
    ref.watch(buildDataSourceProvider) == DataSource.local ||
    ref.watch(dataSourceProvider) == DataSource.local);

/// The unlocked local profile and its open database.
class LocalSession {
  const LocalSession({required this.identity, required this.database});

  final LocalIdentity identity;
  final AppDatabase database;
}

/// The active session. Phase 2 (profile picker and PIN login) sets it; tests set it with an in-memory database
/// (`ProviderScope(overrides: [activeLocalSessionProvider.overrideWith(...)])`).
class ActiveLocalSession extends Notifier<LocalSession?> {
  @override
  LocalSession? build() => null;

  void activate(LocalSession session) => state = session;

  Future<void> deactivate() async {
    final s = state;
    state = null;
    await s?.database.close();
  }
}

final NotifierProvider<ActiveLocalSession, LocalSession?> activeLocalSessionProvider =
    NotifierProvider<ActiveLocalSession, LocalSession?>(ActiveLocalSession.new);

LocalSession _requireSession(Ref ref) {
  final s = ref.watch(activeLocalSessionProvider);
  if (s == null) {
    throw StateError('No local profile is unlocked (DATA_SOURCE=local needs an active session)');
  }
  return s;
}

final Provider<LocalCategoriesRepository> localCategoriesRepositoryProvider =
    Provider<LocalCategoriesRepository>(
        (ref) => LocalCategoriesRepository(_requireSession(ref).database));

final Provider<LocalPlansRepository> localPlansRepositoryProvider =
    Provider<LocalPlansRepository>(
        (ref) => LocalPlansRepository(_requireSession(ref).database));

final Provider<LocalTransactionsRepository> localTransactionsRepositoryProvider =
    Provider<LocalTransactionsRepository>((ref) {
  final s = _requireSession(ref);
  return LocalTransactionsRepository(s.database, s.identity);
});

final Provider<LocalDashboardRepository> localDashboardRepositoryProvider =
    Provider<LocalDashboardRepository>((ref) => LocalDashboardRepository(
          _requireSession(ref).database,
          ref.watch(localPlansRepositoryProvider),
          ref.watch(localTransactionsRepositoryProvider),
        ));

final Provider<LocalRecurringRepository> localRecurringRepositoryProvider =
    Provider<LocalRecurringRepository>((ref) => LocalRecurringRepository(
          _requireSession(ref).database,
          ref.watch(localTransactionsRepositoryProvider),
        ));

final Provider<LocalLoansRepository> localLoansRepositoryProvider =
    Provider<LocalLoansRepository>((ref) => LocalLoansRepository(_requireSession(ref).database));
