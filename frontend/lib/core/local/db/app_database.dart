import 'package:spenticals/core/local/db/seed_categories.dart';
import 'package:spenticals/core/local/db/tables.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

part 'app_database.g.dart';

/// The backend's stable id of a system category: `md5('budgetme.category.<key>')` formatted as a UUID.
String systemCategoryId(String key) {
  final hex = crypto.md5.convert('budgetme.category.$key'.codeUnits).toString();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}

const String metaGroupId = 'group_id';
const Uuid _uuid = Uuid();

/// One profile's database (one SQLite file per profile, or an in-memory executor in tests). Schema and rules:
/// docs/local/LOCAL_FIRST_DESIGN.md.
@DriftDatabase(
  tables: <Type>[
    LocalMeta,
    Categories,
    CategorySettings,
    Plans,
    BudgetAllocations,
    Transactions,
    RecurringRules,
    Loans,
    LoanPayments,
    Investments,
    SpendingRules,
    Receipts,
    ChangeLog,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// [clock] is the source of every `created_at` / `updated_at` / `deleted_at` (inject a fixed one in tests).
  AppDatabase(super.e,
      {DateTime Function()? clock, this.seed = SeedProfile.starter})
      : clock = clock ?? DateTime.now;

  final DateTime Function() clock;

  /// How much of the default category tree a NEW database gets (existing databases are not changed).
  final SeedProfile seed;

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await _createIndexes();
          await _seedSystemCategories();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(transactions, transactions.recurringRuleId);
            await m.createTable(recurringRules);
            await customStatement(
                'CREATE INDEX idx_recurring_group ON recurring_rules (group_id) WHERE deleted_at IS NULL');
          }
          if (from < 3) {
            await m.createTable(loans);
            await m.createTable(loanPayments);
          }
          if (from < 4) await m.createTable(investments);
          if (from < 5) await m.createTable(spendingRules);
          if (from < 6) await m.createTable(receipts);
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Uniqueness rules that need partial indexes (rows with a tombstone do not count).
  Future<void> _createIndexes() async {
    await customStatement(
        'CREATE UNIQUE INDEX uq_category_settings_category ON category_settings (category_id) WHERE deleted_at IS NULL');
    await customStatement(
        'CREATE UNIQUE INDEX uq_plans_group_month_active ON plans (group_id, start_date) '
        "WHERE period_type = 'MONTHLY' AND archived_at IS NULL AND deleted_at IS NULL");
    await customStatement(
        'CREATE UNIQUE INDEX uq_allocations_plan_category ON budget_allocations (plan_id, category_id) WHERE deleted_at IS NULL');
    await customStatement(
        'CREATE INDEX idx_transactions_group_date ON transactions (group_id, txn_date DESC, id DESC) WHERE deleted_at IS NULL');
    await customStatement(
        'CREATE INDEX idx_transactions_category ON transactions (category_id) WHERE deleted_at IS NULL');
    await customStatement(
        'CREATE INDEX idx_changelog_pending ON change_log (synced, seq)');
    await customStatement(
        'CREATE INDEX idx_categories_parent ON categories (parent_id)');
    await customStatement(
        'CREATE INDEX idx_recurring_group ON recurring_rules (group_id) WHERE deleted_at IS NULL');
  }

  Future<void> _seedSystemCategories() async {
    final now = nowMs();
    // Parents first, then children.
    final source = seed == SeedProfile.full
        ? seedCategories
        : seedCategories.where((s) => starterSeedKeys.contains(s.key)).toList();
    final ordered = <SeedCategory>[
      ...source.where((s) => s.parentKey == null),
      ...source.where((s) => s.parentKey != null),
    ];
    await batch((Batch b) {
      for (final s in ordered) {
        b.insert(
          categories,
          CategoriesCompanion.insert(
            id: systemCategoryId(s.key),
            createdAt: now,
            updatedAt: now,
            parentId: Value<String?>(
                s.parentKey == null ? null : systemCategoryId(s.parentKey!)),
            name: s.name,
            icon: Value<String?>(s.icon),
            color: Value<String?>(s.color),
            isSystem: const Value<bool>(true),
            type: s.type,
            sortOrder: Value<int>(s.sortOrder),
            // Identical on every device and in Postgres: nothing to push.
            dirty: const Value<bool>(false),
          ),
        );
      }
    });
  }

  /// Epoch milliseconds of the injected clock.
  int nowMs() => clock().millisecondsSinceEpoch;

  /// The id of this profile's personal group (created on first use, then stable).
  Future<String> groupId() async {
    final row =
        await (select(localMeta)..where((t) => t.key.equals(metaGroupId)))
            .getSingleOrNull();
    if (row != null) return row.value;
    await into(localMeta).insert(
        LocalMetaCompanion.insert(key: metaGroupId, value: _uuid.v4()),
        mode: InsertMode.insertOrIgnore);
    final again =
        await (select(localMeta)..where((t) => t.key.equals(metaGroupId)))
            .getSingle();
    return again.value;
  }

  /// Appends one entry to the change log. Call inside the same transaction as the write.
  Future<void> logChange(String entity, String entityId, String op) =>
      into(changeLog).insert(ChangeLogCompanion.insert(
        entity: entity,
        entityId: entityId,
        op: op,
        at: nowMs(),
      ));

  /// New client-generated id.
  String newId() => _uuid.v4();
}
