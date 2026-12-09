import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart' show dayText, utcDay;
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart' show maxTransactionPaise;
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart' show isoDate, parseIsoDate;

enum InvestmentType {
  mf('MF', 'Mutual fund'),
  stock('STOCK', 'Stocks'),
  fd('FD', 'Fixed deposit'),
  gold('GOLD', 'Gold'),
  realEstate('REAL_ESTATE', 'Property'),
  other('OTHER', 'Other');

  const InvestmentType(this.wire, this.label);

  final String wire;
  final String label;

  static InvestmentType parse(String raw) =>
      InvestmentType.values.firstWhere((t) => t.wire == raw.toUpperCase(), orElse: () => InvestmentType.other);
}

class Holding {
  const Holding({
    required this.id,
    required this.name,
    required this.type,
    required this.investedPaise,
    required this.currentPaise,
    required this.startDate,
    this.note,
  });

  final String id;
  final String name;
  final InvestmentType type;
  final int investedPaise;
  final int currentPaise;
  final DateTime startDate;
  final String? note;

  int get gainPaise => currentPaise - investedPaise;
  double get gainPercent => investedPaise <= 0 ? 0 : gainPaise * 100 / investedPaise;
}

class Portfolio {
  const Portfolio(this.holdings);

  final List<Holding> holdings;

  int get investedPaise => holdings.fold<int>(0, (s, h) => s + h.investedPaise);
  int get currentPaise => holdings.fold<int>(0, (s, h) => s + h.currentPaise);
  int get gainPaise => currentPaise - investedPaise;
  double get gainPercent => investedPaise <= 0 ? 0 : gainPaise * 100 / investedPaise;
}

class HoldingDraft {
  const HoldingDraft({
    required this.name,
    required this.type,
    required this.investedPaise,
    required this.startDate,
    this.currentPaise,
    this.note,
  });

  final String name;
  final InvestmentType type;
  final int investedPaise;

  /// Null: worth what was put in.
  final int? currentPaise;
  final DateTime startDate;
  final String? note;
}

abstract class InvestmentsRepository {
  Future<List<Holding>> list(String groupId);
  Future<void> create(String groupId, HoldingDraft draft);
  Future<void> updateValue(String groupId, String id, int currentPaise);
  Future<void> delete(String groupId, String id);
}

class HttpInvestmentsRepository implements InvestmentsRepository {
  const HttpInvestmentsRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapTransactionError(e);
    }
  }

  static Holding _holding(Map<String, dynamic> j) => Holding(
        id: j['id'] as String,
        name: j['name'] as String,
        type: InvestmentType.parse(j['type'] as String),
        investedPaise: ((j['invested'] as num) * 100).round(),
        currentPaise: ((j['currentValue'] as num) * 100).round(),
        startDate: parseIsoDate(j['startDate']),
        note: j['note'] as String?,
      );

  @override
  Future<List<Holding>> list(String groupId) => _run(() async {
        final r = await _dio.get<Object?>(ApiEndpoints.groupInvestments(groupId));
        final data = (r.data! as Map<String, dynamic>)['data'] as List<dynamic>;
        return [for (final j in data) _holding(j as Map<String, dynamic>)];
      });

  @override
  Future<void> create(String groupId, HoldingDraft d) => _run(() async {
        await _dio.post<Object?>(ApiEndpoints.groupInvestments(groupId), data: <String, dynamic>{
          'name': d.name.trim(),
          'type': d.type.wire,
          'invested': paiseToWire(d.investedPaise),
          if (d.currentPaise != null) 'currentValue': paiseToWire(d.currentPaise!),
          'startDate': isoDate(d.startDate),
          if (d.note != null && d.note!.trim().isNotEmpty) 'note': d.note!.trim(),
        });
      });

  @override
  Future<void> updateValue(String groupId, String id, int currentPaise) => _run(() async {
        await _dio.patch<Object?>('${ApiEndpoints.groupInvestments(groupId)}/$id',
            data: <String, dynamic>{'currentValue': paiseToWire(currentPaise)});
      });

  @override
  Future<void> delete(String groupId, String id) => _run(() async {
        await _dio.delete<Object?>('${ApiEndpoints.groupInvestments(groupId)}/$id');
      });
}

/// Holdings of one on-device profile (same rules as the server).
class LocalInvestmentsRepository implements InvestmentsRepository {
  LocalInvestmentsRepository(this._db);

  final AppDatabase _db;

  Future<void> _group(String groupId) async {
    if (await _db.groupId() != groupId) throw const TransactionNotFoundFailure('Group not found');
  }

  void _value(int paise, {required bool zeroAllowed}) {
    if (paise < 0 || (!zeroAllowed && paise == 0) || paise > maxTransactionPaise) {
      throw const TransactionValidationFailure('Enter a valid amount');
    }
  }

  @override
  Future<List<Holding>> list(String groupId) async {
    await _group(groupId);
    final rows = await (_db.select(_db.investments)
          ..where((i) => i.groupId.equals(groupId) & i.deletedAt.isNull())
          ..orderBy([(i) => OrderingTerm.asc(i.startDate), (i) => OrderingTerm.asc(i.id)]))
        .get();
    return <Holding>[
      for (final r in rows)
        Holding(
          id: r.id,
          name: r.name,
          type: InvestmentType.parse(r.type),
          investedPaise: r.investedPaise,
          currentPaise: r.currentPaise,
          startDate: DateTime(utcDay(r.startDate).year, utcDay(r.startDate).month, utcDay(r.startDate).day),
          note: r.note,
        ),
    ];
  }

  @override
  Future<void> create(String groupId, HoldingDraft d) async {
    await _group(groupId);
    final name = d.name.trim();
    if (name.isEmpty || name.runes.length > 200) {
      throw const TransactionValidationFailure('Enter a name');
    }
    _value(d.investedPaise, zeroAllowed: false);
    if (d.currentPaise != null) _value(d.currentPaise!, zeroAllowed: true);
    await _db.transaction(() async {
      final id = _db.newId();
      final now = _db.nowMs();
      final note = d.note?.trim();
      await _db.into(_db.investments).insert(InvestmentsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            groupId: groupId,
            name: name,
            type: d.type.wire,
            investedPaise: d.investedPaise,
            currentPaise: d.currentPaise ?? d.investedPaise,
            startDate: dayText(d.startDate),
            note: Value<String?>(note == null || note.isEmpty ? null : note),
          ));
      await _db.logChange('investment', id, 'insert');
    });
  }

  Future<void> _write(String groupId, String id, InvestmentsCompanion change, String op) async {
    await _group(groupId);
    await _db.transaction(() async {
      final n = await (_db.update(_db.investments)
            ..where((i) => i.id.equals(id) & i.groupId.equals(groupId) & i.deletedAt.isNull()))
          .write(change.copyWith(updatedAt: Value<int>(_db.nowMs()), dirty: const Value<bool>(true)));
      if (n == 0) throw const TransactionNotFoundFailure('Investment not found');
      await _db.logChange('investment', id, op);
    });
  }

  @override
  Future<void> updateValue(String groupId, String id, int currentPaise) async {
    _value(currentPaise, zeroAllowed: true);
    await _write(groupId, id, InvestmentsCompanion(currentPaise: Value<int>(currentPaise)), 'update');
  }

  @override
  Future<void> delete(String groupId, String id) =>
      _write(groupId, id, InvestmentsCompanion(deletedAt: Value<int?>(_db.nowMs())), 'delete');
}

final Provider<InvestmentsRepository> investmentsRepositoryProvider = Provider<InvestmentsRepository>((Ref ref) {
  if (ref.watch(dataSourceProvider) != DataSource.local) {
    return HttpInvestmentsRepository(ref.watch(dioProvider));
  }
  final session = ref.watch(activeLocalSessionProvider);
  if (session == null) throw StateError('No local profile is unlocked');
  return LocalInvestmentsRepository(session.database);
});
