import 'package:budgetme/features/categories/data/categories_repository.dart';
import 'package:budgetme/features/categories/data/category_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A group's categories for one [CategoriesQuery] (loading / data / error come from the AsyncValue; "empty" is a
/// list without categories). Other modules (pickers) read it with `includeHidden: false` so hidden and archived
/// categories are not offered; the manage screen asks for hidden ones too.
final AutoDisposeFutureProviderFamily<CategoryList, CategoriesQuery>
    categoryListProvider =
    FutureProvider.autoDispose.family<CategoryList, CategoriesQuery>(
  (ref, q) => ref.watch(categoriesRepositoryProvider).list(
        q.groupId,
        type: q.type,
        includeHidden: q.includeHidden,
        includeArchived: q.includeArchived,
      ),
);
