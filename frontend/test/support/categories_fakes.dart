import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/mock_categories_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Overrides that serve the Categories and Icon manager screens from the in-memory test double. The roles match
/// `mockGroups()`: ADMIN in g-personal and g-family, EDITOR in g-business, VIEWER in g-flat.
List<Override> categoriesOverrides([CategoriesRepository? repo]) => <Override>[
      categoriesRepositoryProvider
          .overrideWithValue(repo ?? MockCategoriesRepository()),
    ];
