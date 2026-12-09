import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:spenticals/core/local/db/app_database.dart';

/// How much of a profile an upload carries, shown to the person before they confirm.
class ExportCounts {
  const ExportCounts({required this.transactions, required this.plans, required this.categories});

  final int transactions;
  final int plans;
  final int categories;
}

/// The key of the photos in [exportProfile].
const String receiptsKey = 'receipts';

String _rupees(int paise) => '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';

/// Everything of an offline profile in the shape of `POST /users/me/import`. Deleted rows stay behind; the default
/// categories are not sent (the server has them under the same ids).
Future<Map<String, Object?>> exportProfile(AppDatabase db) => db.transaction(() async {
      final categories = await (db.select(db.categories)
            ..where((c) => c.deletedAt.isNull() & c.isSystem.equals(false)))
          .get();
      final settings = await (db.select(db.categorySettings)..where((s) => s.deletedAt.isNull())).get();
      final plans = await (db.select(db.plans)..where((p) => p.deletedAt.isNull())).get();
      final allocations = await (db.select(db.budgetAllocations)..where((a) => a.deletedAt.isNull())).get();
      final transactions = await (db.select(db.transactions)..where((t) => t.deletedAt.isNull())).get();
      final rules = await (db.select(db.recurringRules)..where((r) => r.deletedAt.isNull())).get();
      final loans = await (db.select(db.loans)..where((l) => l.deletedAt.isNull())).get();
      final payments = await (db.select(db.loanPayments)..where((p) => p.deletedAt.isNull())).get();
      final holdings = await (db.select(db.investments)..where((i) => i.deletedAt.isNull())).get();
      final spendingRules = await (db.select(db.spendingRules)..where((r) => r.deletedAt.isNull())).get();
      // A rule on a category that was deleted since would be refused by the server.
      final usable = <String>{
        for (final c in await (db.select(db.categories)..where((c) => c.deletedAt.isNull())).get()) c.id,
      };
      final live = <String>{for (final t in transactions) t.id};
      final receipts = await db.select(db.receipts).get();
      return <String, Object?>{
        // Not part of the import request: the gateway sends each photo on its own afterwards.
        receiptsKey: <Object?>[
          for (final r in receipts.where((r) => live.contains(r.transactionId)))
            <String, Object?>{'transactionId': r.transactionId, 'contentType': r.contentType, 'bytes': r.bytes},
        ],
        'categories': <Object?>[
          for (final c in categories)
            <String, Object?>{
              'id': c.id,
              'parentId': c.parentId,
              'name': c.name,
              'type': c.type,
              'icon': c.icon,
              'color': c.color,
              'sortOrder': c.sortOrder,
              'archived': c.archivedAt != null,
            },
        ],
        'categorySettings': <Object?>[
          for (final s in settings)
            <String, Object?>{
              'categoryId': s.categoryId,
              'displayName': s.displayName,
              'icon': s.icon,
              'color': s.color,
              'hidden': s.hidden,
            },
        ],
        'plans': <Object?>[
          for (final p in plans)
            <String, Object?>{
              'id': p.id,
              'name': p.name,
              'startDate': p.startDate,
              'totalAmount': _rupees(p.totalPaise),
              'archived': p.archivedAt != null,
              'allocations': <Object?>[
                for (final a in allocations.where((a) => a.planId == p.id))
                  <String, Object?>{
                    'categoryId': a.categoryId,
                    'amount': _rupees(a.amountPaise),
                    'alertThresholdPct': a.alertThresholdPct,
                  },
              ],
            },
        ],
        'recurring': <Object?>[
          for (final r in rules)
            <String, Object?>{
              'id': r.id,
              'categoryId': r.categoryId,
              'type': r.type,
              'amount': _rupees(r.amountPaise),
              'description': r.description,
              'frequency': r.frequency,
              'startDate': r.startDate,
              'endDate': r.endDate,
              'lastCreated': r.lastCreated,
            },
        ],
        'loans': <Object?>[
          for (final l in loans)
            <String, Object?>{
              'id': l.id,
              'loan': <String, Object?>{
                'direction': l.direction,
                'name': l.name,
                'principal': _rupees(l.principalPaise),
                'interestRate': l.interestRate,
                'emi': l.emiPaise == null ? null : _rupees(l.emiPaise!),
                'startDate': l.startDate,
                'dueDate': l.dueDate,
                'note': l.note,
              },
              'payments': <Object?>[
                for (final p in payments.where((p) => p.loanId == l.id))
                  <String, Object?>{
                    'id': p.id,
                    'payment': <String, Object?>{'amount': _rupees(p.amountPaise), 'paidOn': p.paidOn, 'note': p.note},
                  },
              ],
            },
        ],
        'investments': <Object?>[
          for (final i in holdings)
            <String, Object?>{
              'id': i.id,
              'investment': <String, Object?>{
                'name': i.name,
                'type': i.type,
                'invested': _rupees(i.investedPaise),
                'currentValue': _rupees(i.currentPaise),
                'startDate': i.startDate,
                'note': i.note,
              },
            },
        ],
        'rules': <Object?>[
          for (final r in spendingRules.where((r) => r.categoryId == null || usable.contains(r.categoryId)))
            <String, Object?>{
              'id': r.id,
              'rule': <String, Object?>{
                'kind': r.kind,
                'keyword': r.keyword,
                'categoryId': r.categoryId,
                'amount': r.amountPaise == null ? null : _rupees(r.amountPaise!),
              },
            },
        ],
        'transactions': <Object?>[
          for (final t in transactions)
            <String, Object?>{
              'id': t.id,
              'categoryId': t.categoryId,
              'type': t.type,
              'amount': _rupees(t.amountPaise),
              'txnDate': t.txnDate,
              'description': t.description,
              'createdAt': DateTime.fromMillisecondsSinceEpoch(t.createdAt, isUtc: true).toIso8601String(),
            },
        ],
      };
    });

ExportCounts countsOf(Map<String, Object?> data) => ExportCounts(
      transactions: (data['transactions']! as List<Object?>).length,
      plans: (data['plans']! as List<Object?>).length,
      categories: (data['categories']! as List<Object?>).length,
    );
