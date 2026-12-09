import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/online/profile_export.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/receipts/data/receipts_repository.dart';
import 'package:spenticals/features/receipts/presentation/widgets/receipt_widgets.dart';

import '../../support/local_db.dart';
import '../../support/page_harness.dart';
import '../../support/receipts_fakes.dart';

void main() {
  final jpeg = Uint8List.fromList(<int>[0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);

  test('a photo is kept with its entry, travels with the upload and goes when the entry is deleted', () async {
    final h = await LocalHarness.create();
    addTearDown(h.close);
    final repo = LocalReceiptsRepository(h.db);
    final txn = await h.transactions.create(h.group,
        type: CategoryType.expense,
        amountPaise: 5000,
        categoryId: h.sys('expense.groceries.milk_dairy'),
        date: DateTime(2026, 11, 10));

    expect(await repo.get(h.group, txn.id), isNull);
    await expectLater(repo.save(h.group, txn.id, Uint8List.fromList(<int>[1, 2, 3])), throwsA(isA<Object>()));
    await expectLater(repo.save(h.group, txn.id, Uint8List(maxReceiptBytes + 1)), throwsA(isA<Object>()));
    await repo.save(h.group, txn.id, jpeg);
    await repo.save(h.group, txn.id, jpeg); // replaces
    expect(await repo.get(h.group, txn.id), jpeg);

    final sent = (await exportProfile(h.db))[receiptsKey]! as List<Object?>;
    expect(sent.single, containsPair('contentType', 'image/jpeg'));

    await h.transactions.delete(h.group, txn.id);
    expect((await exportProfile(h.db))[receiptsKey], isEmpty);
    expect(await h.db.select(h.db.receipts).get(), isEmpty);
  });

  testWidgets('a photo is added to a saved entry and removed again', (tester) async {
    final repo = FakeReceiptsRepository();
    await pumpAppPage(tester, '/r',
        const Scaffold(body: ReceiptSection(groupId: 'g-personal', transactionId: 't1', canModify: true)),
        overrides: <Override>[
          ...receiptsOverrides(repo),
          receiptPickerProvider.overrideWithValue((_) async => jpeg),
        ]);
    await tester.tap(find.text('Add receipt photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await tester.pumpAndSettle();
    expect(repo.photos['t1'], jpeg);
    await tester.tap(find.text('Remove photo'));
    await tester.pumpAndSettle();
    expect(repo.photos, isEmpty);
    expect(find.text('Add receipt photo'), findsOneWidget);
  });
}
