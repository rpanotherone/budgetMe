import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/splits/data/splits_repository.dart';

class FakeSplitsRepository implements SplitsRepository {
  static const SplitPerson me = SplitPerson('1', 'Asha Verma');
  static const SplitPerson other = SplitPerson('2', 'Ben Kumar with a rather long name');

  final List<SplitDraft> added = <SplitDraft>[];

  @override
  Future<SplitOverview> overview(String groupId) async => SplitOverview(
        splits: <Split>[
          Split(
              id: 's1',
              description: 'Dinner at the beach shack',
              paise: 360000,
              date: DateTime(2026, 11, 20),
              paidBy: me,
              shares: const <SplitShare>[SplitShare(me, 180000), SplitShare(other, 180000)],
              canDelete: true),
        ],
        settlements: <Settlement>[
          Settlement(id: 'p1', from: other, to: me, paise: 50000, date: DateTime(2026, 11, 21), canDelete: true),
        ],
        balances: const <SplitBalance>[SplitBalance(me, 130000), SplitBalance(other, -130000)],
        transfers: const <Transfer>[Transfer(other, me, 130000)],
      );

  @override
  Future<void> add(String groupId, SplitDraft draft) async => added.add(draft);
  @override
  Future<void> delete(String groupId, String splitId) async {}
  @override
  Future<void> settle(String groupId,
      {required String from, required String to, required int paise, required DateTime date}) async {}
  @override
  Future<void> deleteSettlement(String groupId, String settlementId) async {}
}

List<Override> splitsOverrides([SplitsRepository? repo]) =>
    <Override>[splitsRepositoryProvider.overrideWithValue(repo ?? FakeSplitsRepository())];
