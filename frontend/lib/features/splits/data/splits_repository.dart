import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart' show isoDate, parseIsoDate;

enum SplitMode {
  equal('EQUAL', 'Equally'),
  exact('EXACT', 'By amount'),
  percent('PERCENT', 'By percentage');

  const SplitMode(this.wire, this.label);

  final String wire;
  final String label;
}

class SplitPerson {
  const SplitPerson(this.userId, this.name);

  final String userId;
  final String name;
}

class SplitShare {
  const SplitShare(this.person, this.paise);

  final SplitPerson person;
  final int paise;
}

class Split {
  const Split({
    required this.id,
    required this.description,
    required this.paise,
    required this.date,
    required this.paidBy,
    required this.shares,
    required this.canDelete,
  });

  final String id;
  final String description;
  final int paise;
  final DateTime date;
  final SplitPerson paidBy;
  final List<SplitShare> shares;
  final bool canDelete;
}

class Settlement {
  const Settlement({
    required this.id,
    required this.from,
    required this.to,
    required this.paise,
    required this.date,
    required this.canDelete,
  });

  final String id;
  final SplitPerson from;
  final SplitPerson to;
  final int paise;
  final DateTime date;
  final bool canDelete;
}

class SplitBalance {
  const SplitBalance(this.person, this.paise, {this.member = true});

  final SplitPerson person;

  /// Positive: the others owe this person.
  final int paise;
  final bool member;
}

class Transfer {
  const Transfer(this.from, this.to, this.paise);

  final SplitPerson from;
  final SplitPerson to;
  final int paise;
}

class SplitOverview {
  const SplitOverview({
    required this.splits,
    required this.settlements,
    required this.balances,
    required this.transfers,
  });

  final List<Split> splits;
  final List<Settlement> settlements;
  final List<SplitBalance> balances;
  final List<Transfer> transfers;
}

class SplitDraft {
  const SplitDraft({
    required this.description,
    required this.paise,
    required this.date,
    required this.paidBy,
    required this.mode,
    required this.shares,
  });

  final String description;
  final int paise;
  final DateTime date;
  final String paidBy;
  final SplitMode mode;

  /// Who takes part, and their value: paise for [SplitMode.exact], hundredths of a percent for
  /// [SplitMode.percent], ignored for [SplitMode.equal].
  final Map<String, int> shares;
}

/// Group splits live on the server only: they need shared groups.
abstract class SplitsRepository {
  Future<SplitOverview> overview(String groupId);
  Future<void> add(String groupId, SplitDraft draft);
  Future<void> delete(String groupId, String splitId);
  Future<void> settle(String groupId, {required String from, required String to, required int paise, required DateTime date});
  Future<void> deleteSettlement(String groupId, String settlementId);
}

class HttpSplitsRepository implements SplitsRepository {
  const HttpSplitsRepository(this._dio);

  final Dio _dio;

  Future<T> _run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on DioException catch (e) {
      throw mapTransactionError(e);
    }
  }

  static int _paise(Object? v) => ((v! as num) * 100).round();

  static SplitPerson _person(Object? j) {
    final m = j! as Map<String, dynamic>;
    return SplitPerson(m['userId'] as String, (m['name'] as String?) ?? '');
  }

  static List<Map<String, dynamic>> _list(Object? v) => (v! as List<dynamic>).cast<Map<String, dynamic>>();

  @override
  Future<SplitOverview> overview(String groupId) => _run(() async {
        final r = await _dio.get<Object?>(ApiEndpoints.groupSplits(groupId));
        final data = (r.data! as Map<String, dynamic>)['data'] as Map<String, dynamic>;
        return SplitOverview(
          splits: <Split>[
            for (final j in _list(data['splits']))
              Split(
                id: j['id'] as String,
                description: j['description'] as String,
                paise: _paise(j['amount']),
                date: parseIsoDate(j['date']),
                paidBy: _person(j['paidBy']),
                shares: <SplitShare>[for (final s in _list(j['shares'])) SplitShare(_person(s), _paise(s['amount']))],
                canDelete: j['canDelete'] as bool? ?? false,
              ),
          ],
          settlements: <Settlement>[
            for (final j in _list(data['settlements']))
              Settlement(
                id: j['id'] as String,
                from: _person(j['from']),
                to: _person(j['to']),
                paise: _paise(j['amount']),
                date: parseIsoDate(j['date']),
                canDelete: j['canDelete'] as bool? ?? false,
              ),
          ],
          balances: <SplitBalance>[
            for (final j in _list(data['balances']))
              SplitBalance(_person(j), _paise(j['net']), member: j['member'] as bool? ?? true),
          ],
          transfers: <Transfer>[
            for (final j in _list(data['transfers'])) Transfer(_person(j['from']), _person(j['to']), _paise(j['amount'])),
          ],
        );
      });

  @override
  Future<void> add(String groupId, SplitDraft d) => _run(() async {
        await _dio.post<Object?>(ApiEndpoints.groupSplits(groupId), data: <String, dynamic>{
          'description': d.description.trim(),
          'amount': paiseToWire(d.paise),
          'date': isoDate(d.date),
          'paidBy': d.paidBy,
          'mode': d.mode.wire,
          'shares': <Map<String, dynamic>>[
            for (final e in d.shares.entries)
              <String, dynamic>{'userId': e.key, if (d.mode != SplitMode.equal) 'value': paiseToWire(e.value)},
          ],
        });
      });

  @override
  Future<void> delete(String groupId, String splitId) => _run(() async {
        await _dio.delete<Object?>('${ApiEndpoints.groupSplits(groupId)}/$splitId');
      });

  @override
  Future<void> settle(String groupId,
          {required String from, required String to, required int paise, required DateTime date}) =>
      _run(() async {
        await _dio.post<Object?>('${ApiEndpoints.groupSplits(groupId)}/settlements', data: <String, dynamic>{
          'fromUser': from,
          'toUser': to,
          'amount': paiseToWire(paise),
          'date': isoDate(date),
        });
      });

  @override
  Future<void> deleteSettlement(String groupId, String settlementId) => _run(() async {
        await _dio.delete<Object?>('${ApiEndpoints.groupSplits(groupId)}/settlements/$settlementId');
      });
}

final Provider<SplitsRepository> splitsRepositoryProvider =
    Provider<SplitsRepository>((Ref ref) => HttpSplitsRepository(ref.watch(dioProvider)));
