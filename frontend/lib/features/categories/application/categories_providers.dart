import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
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

/// Which top-level categories are unfolded on the Categories screen (by id). Kept here, not in the row, so the state
/// survives the list reloading after a save. In memory only: everything starts folded.
class ExpandedCategories extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void toggle(String id) {
    state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
  }

  void open(String id) {
    if (!state.contains(id)) state = {...state, id};
  }
}

final NotifierProvider<ExpandedCategories, Set<String>>
    expandedCategoriesProvider =
    NotifierProvider<ExpandedCategories, Set<String>>(ExpandedCategories.new);
