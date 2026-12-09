import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/investments/data/investments_repository.dart';

class FakeInvestmentsRepository implements InvestmentsRepository {
  @override
  Future<List<Holding>> list(String groupId) async => <Holding>[
        Holding(
            id: 'i1',
            name: 'A rather long mutual fund name, direct growth plan',
            type: InvestmentType.mf,
            investedPaise: 5000000,
            currentPaise: 5760000,
            startDate: DateTime(2025, 4, 1)),
        Holding(
            id: 'i2',
            name: 'Stocks',
            type: InvestmentType.stock,
            investedPaise: 2000000,
            currentPaise: 1800000,
            startDate: DateTime(2026, 1, 1)),
      ];

  @override
  Future<void> create(String groupId, HoldingDraft draft) async {}
  @override
  Future<void> updateValue(String groupId, String id, int currentPaise) async {}
  @override
  Future<void> delete(String groupId, String id) async {}
}

List<Override> investmentsOverrides() =>
    <Override>[investmentsRepositoryProvider.overrideWithValue(FakeInvestmentsRepository())];
