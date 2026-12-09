import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/online/profile_export.dart';
import 'package:spenticals/features/loans/data/loan_models.dart';
import 'package:spenticals/features/loans/data/local_loans_repository.dart';

import '../../support/local_db.dart';

void main() {
  test('balance follows repayments, limits apply, deleted loans disappear, and upload carries them', () async {
    final h = await LocalHarness.create();
    addTearDown(h.close);
    final repo = LocalLoansRepository(h.db);
    await repo.create(
        h.group,
        LoanDraft(
            direction: LoanDirection.borrowed,
            name: 'Car',
            principalPaise: 100000,
            emiPaise: 10000,
            startDate: DateTime(2026, 9, 1),
            dueDate: DateTime(2026, 10, 1)));
    var loan = (await repo.list(h.group)).single;
    expect(loan.isOverdue(fixedNow()), isTrue);

    await repo.addPayment(h.group, loan.id, amountPaise: 40000, paidOn: DateTime(2026, 11, 1));
    loan = (await repo.list(h.group)).single;
    expect((loan.outstandingPaise, LoanTotals.of([loan]).iOwePaise, LoanTotals.of([loan]).emiPaise),
        (60000, 60000, 10000));
    await expectLater(repo.addPayment(h.group, loan.id, amountPaise: 60001, paidOn: DateTime(2026, 11, 2)),
        throwsA(isA<Object>()));

    final upload = await exportProfile(h.db);
    final sent = (upload['loans']! as List<Object?>).single! as Map<String, Object?>;
    expect((sent['payments']! as List<Object?>), hasLength(1));
    expect((sent['loan']! as Map<String, Object?>)['principal'], '1000.00');

    await repo.addPayment(h.group, loan.id, amountPaise: 60000, paidOn: DateTime(2026, 11, 3));
    loan = (await repo.list(h.group)).single;
    expect((loan.settled, LoanTotals.of([loan]).emiPaise), (true, 0));
    await repo.deletePayment(h.group, loan.id, loan.payments.first.id);
    expect((await repo.list(h.group)).single.settled, isFalse);
    await repo.delete(h.group, loan.id);
    expect(await repo.list(h.group), isEmpty);
  });
}
