import 'package:spenticals/core/network/api_response.dart';

/// Income or expense. One category model serves both (owner decision D1); the type is fixed at creation.
enum CategoryType {
  expense('Expense'),
  income('Income');

  const CategoryType(this.label);

  final String label;

  /// Wire value (EXPENSE / INCOME).
  String get apiValue => name.toUpperCase();

  static CategoryType parse(Object? raw) {
    final value = '$raw'.toUpperCase();
    for (final t in CategoryType.values) {
      if (t.apiValue == value) return t;
    }
    throw const ApiFormatException();
  }
}

/// A category as the Categories API returns it (docs/categories/CATEGORIES_API.md). [name], [icon] and [color] are
/// the values EFFECTIVE for the group (a system category shows the group's override). [children] is filled only in
/// the tree of a list response.
class Category {
  const Category({
    required this.id,
    required this.type,
    required this.name,
    this.parentId,
    this.defaultName,
    this.icon,
    this.color,
    this.isSystem = false,
    this.hidden = false,
    this.archived = false,
    this.overridden = false,
    this.sortOrder = 0,
    this.childCount = 0,
    this.children = const <Category>[],
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    final kids = json['children'];
    return Category(
      id: json['id'] as String,
      parentId: json['parentId'] as String?,
      type: CategoryType.parse(json['type']),
      name: json['name'] as String,
      defaultName: json['defaultName'] as String?,
      icon: json['icon'] as String?,
      color: json['color'] as String?,
      isSystem: json['isSystem'] as bool? ?? false,
      hidden: json['hidden'] as bool? ?? false,
      archived: json['archived'] as bool? ?? false,
      overridden: json['overridden'] as bool? ?? false,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      childCount: (json['childCount'] as num?)?.toInt() ?? 0,
      children: kids is List
          ? <Category>[
              for (final k in kids) Category.fromJson(k as Map<String, dynamic>),
            ]
          : const <Category>[],
    );
  }

  final String id;
  final String? parentId;
  final CategoryType type;
  final String name;

  /// The shared name of a system category (null for custom ones), for a "renamed from" hint.
  final String? defaultName;
  final String? icon;
  final String? color;
  final bool isSystem;
  final bool hidden;
  final bool archived;

  /// The group set a name, icon or colour override (system categories only).
  final bool overridden;
  final int sortOrder;

  /// Sub-categories that are not archived (hidden ones included).
  final int childCount;
  final List<Category> children;

  bool get isTopLevel => parentId == null;

  /// "Renamed from X" is worth showing.
  bool get isRenamed => isSystem && defaultName != null && defaultName != name;
}

/// `GET /groups/{id}/categories`: the tree (top-level categories with their [Category.children]) and the number
/// of TOP-LEVEL categories per type for the tab labels.
class CategoryList {
  const CategoryList({required this.categories, required this.counts});

  factory CategoryList.fromJson(Map<String, dynamic> json) {
    final counts = json['counts'];
    final list = json['categories'];
    if (list is! List) throw const ApiFormatException();
    int count(String key) =>
        counts is Map ? (counts[key] as num?)?.toInt() ?? 0 : 0;
    return CategoryList(
      categories: <Category>[
        for (final c in list) Category.fromJson(c as Map<String, dynamic>),
      ],
      counts: <CategoryType, int>{
        for (final t in CategoryType.values) t: count(t.apiValue),
      },
    );
  }

  final List<Category> categories;
  final Map<CategoryType, int> counts;

  int countOf(CategoryType type) => counts[type] ?? 0;

  /// Top-level categories of [type], in server order.
  List<Category> ofType(CategoryType type) => <Category>[
        for (final c in categories)
          if (c.type == type) c,
      ];

  /// A category (top-level or child) by id, or null.
  Category? find(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
      for (final k in c.children) {
        if (k.id == id) return k;
      }
    }
    return null;
  }

  /// Name of the parent of [c], or null for a top-level category.
  String? parentNameOf(Category c) {
    final pid = c.parentId;
    if (pid == null) return null;
    for (final p in categories) {
      if (p.id == pid) return p.name;
    }
    return null;
  }
}

/// What a list call asks for. Value equality so it can key a Riverpod family.
class CategoriesQuery {
  const CategoriesQuery({
    required this.groupId,
    this.type,
    this.includeHidden = false,
    this.includeArchived = false,
  });

  final String groupId;

  /// Null = both types.
  final CategoryType? type;
  final bool includeHidden;
  final bool includeArchived;

  @override
  bool operator ==(Object other) =>
      other is CategoriesQuery &&
      other.groupId == groupId &&
      other.type == type &&
      other.includeHidden == includeHidden &&
      other.includeArchived == includeArchived;

  @override
  int get hashCode =>
      Object.hash(groupId, type, includeHidden, includeArchived);
}
