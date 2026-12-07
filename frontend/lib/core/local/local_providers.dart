import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/budgets/data/local_plans_repository.dart';
import 'package:spenticals/features/categories/data/local_categories_repository.dart';
import 'package:spenticals/features/home/data/local_dashboard_repository.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart';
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

/// Build-time switch: `--dart-define=DATA_SOURCE=local` or `remote` (default).
const String _dataSourceDefine =
    String.fromEnvironment('DATA_SOURCE', defaultValue: 'remote');

/// Selects the repositories of Categories, Plans, Transactions and Home. Tests override it.
final Provider<DataSource> dataSourceProvider =
    Provider<DataSource>((ref) => DataSource.parse(_dataSourceDefine));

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
