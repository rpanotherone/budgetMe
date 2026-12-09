import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/online/profile_export.dart';
import 'package:spenticals/features/investments/data/investments_repository.dart';

import '../../support/local_db.dart';

void main() {
  test('holdings: value defaults to what was put in, updates by hand, and travels with the upload', () async {
    final h = await LocalHarness.create();
    addTearDown(h.close);
    final repo = LocalInvestmentsRepository(h.db);
    await repo.create(h.group,
        HoldingDraft(name: 'PPF', type: InvestmentType.other, investedPaise: 100000, startDate: DateTime(2026, 1, 1)));
    var p = Portfolio(await repo.list(h.group));
    expect((p.currentPaise, p.gainPaise), (100000, 0));

    await repo.updateValue(h.group, p.holdings.single.id, 110000);
    p = Portfolio(await repo.list(h.group));
    expect((p.gainPaise, p.gainPercent), (10000, 10));
    await expectLater(repo.updateValue(h.group, p.holdings.single.id, -1), throwsA(isA<Object>()));

    final upload = await exportProfile(h.db);
    final sent = (upload['investments']! as List<Object?>).single! as Map<String, Object?>;
    expect((sent['investment']! as Map<String, Object?>)['currentValue'], '1100.00');

    await repo.delete(h.group, p.holdings.single.id);
    expect(await repo.list(h.group), isEmpty);
  });
}
