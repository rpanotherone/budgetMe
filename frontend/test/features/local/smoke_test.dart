import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';

void main() {
  test('seeded tree has 21 top-level categories', () async {
    final h = await LocalHarness.create();
    final l = await h.categories.list(h.group);
    expect(l.countOf(CategoryType.expense), 15);
    expect(l.countOf(CategoryType.income), 6);
    await h.close();
  });
}
