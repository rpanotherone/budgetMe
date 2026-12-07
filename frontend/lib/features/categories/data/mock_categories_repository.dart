import 'package:spenticals/core/theme/category_colors.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/icons/data/category_icons.dart';

class _Rec {
  _Rec({
    required this.id,
    required this.type,
    required this.name,
    this.groupId,
    this.parentId,
    this.icon,
    this.color,
    this.sortOrder = 0,
  });

  final String id;
  final String? groupId; // null = system
  String? parentId;
  final CategoryType type;
  String name;
  String? icon;
  String? color;
  final int sortOrder;
  bool archived = false;

  bool get isSystem => groupId == null;
}

class _Override {
  String? displayName;
  String? icon;
  String? color;
  bool hidden = false;

  bool get isEmpty =>
      displayName == null && icon == null && color == null && !hidden;
}

/// In-memory [CategoriesRepository] that follows the server rules in docs/categories/CATEGORIES_API.md (roles,
/// group scope, two levels, type, sibling-name uniqueness, override model, archive / delete rules, order, counts).
/// It is the test double for widget tests and never used by the running app.
class MockCategoriesRepository implements CategoriesRepository {
  MockCategoriesRepository({
    Map<String, GroupRole>? roles,
    Set<String>? inUse,
    this.failure,
    bool seeded = true,
  })  : roles = roles ?? mockCategoryRoles(),
        inUse = inUse ?? <String>{} {
    if (seeded) _seed();
  }

  /// A repository whose every call throws [failure].
  MockCategoriesRepository.failing(CategoryFailure this.failure)
      : roles = mockCategoryRoles(),
        inUse = <String>{} {
    _seed();
  }

  /// My role per group id; a group that is not here is `Group not found` (outsider).
  final Map<String, GroupRole> roles;

  /// Category ids used by transactions, budgets or plans (delete answers 409 for them).
  final Set<String> inUse;

  /// When set, every call throws it.
  CategoryFailure? failure;

  /// Calls received, e.g. `hide:g-family:sys-groceries`; for assertions.
  final List<String> calls = <String>[];

  static const String groupMissing = 'Group not found';

  final List<_Rec> _recs = <_Rec>[];
  // groupId -> categoryId -> override
  final Map<String, Map<String, _Override>> _overrides =
      <String, Map<String, _Override>>{};
  int _seq = 0;

  void _seed() {
    var order = 0;
    void top(String id, CategoryType t, String name, String icon, String color,
        [List<(String, String)> kids = const <(String, String)>[]]) {
      _recs.add(_Rec(
          id: id,
          type: t,
          name: name,
          icon: icon,
          color: color,
          sortOrder: (++order) * 10));
      var k = 0;
      for (final (kid, kname) in kids) {
        _recs.add(_Rec(
            id: kid,
            type: t,
            name: kname,
            parentId: id,
            icon: icon,
            color: color,
            sortOrder: (++k) * 10));
      }
    }

    top('sys-housing', CategoryType.expense, 'Housing & rent', 'home',
        '#8B5CF6', <(String, String)>[
      ('sys-rent', 'Rent'),
      ('sys-repairs', 'Maintenance & repairs'),
    ]);
    top('sys-groceries', CategoryType.expense, 'Groceries', 'shopping_cart',
        '#10B981', <(String, String)>[
      ('sys-veg', 'Vegetables & fruits'),
      ('sys-milk', 'Milk & dairy'),
    ]);
    top('sys-dining', CategoryType.expense, 'Dining out', 'restaurant',
        '#EF4444', <(String, String)>[
      ('sys-restaurants', 'Restaurants'),
      ('sys-cafes', 'Cafes & chai'),
    ]);
    top('sys-transport', CategoryType.expense, 'Transport', 'directions_car',
        '#3B82F6', <(String, String)>[('sys-fuel', 'Fuel')]);
    top('sys-salary', CategoryType.income, 'Salary', 'paid', '#10B981',
        <(String, String)>[
      ('sys-monthly', 'Monthly salary'),
      ('sys-bonus', 'Bonus & incentives'),
    ]);
    top('sys-business', CategoryType.income, 'Business', 'business', '#F59E0B');
  }

  void _enter(String call) {
    calls.add(call);
    final f = failure;
    if (f != null) throw f;
  }

  GroupRole _role(String groupId) {
    final r = roles[groupId];
    if (r == null) throw const CategoryNotFoundFailure(groupMissing);
    return r;
  }

  GroupRole _writer(String groupId) {
    final r = _role(groupId);
    if (!r.canWrite) {
      throw const CategoryForbiddenFailure(
          'You do not have permission to do this in this group');
    }
    return r;
  }

  _Override? _ov(String groupId, String id) => _overrides[groupId]?[id];

  _Override _ovFor(String groupId, String id) =>
      (_overrides[groupId] ??= <String, _Override>{})
          .putIfAbsent(id, _Override.new);

  void _tidy(String groupId, String id) {
    if (_ov(groupId, id)?.isEmpty ?? false) _overrides[groupId]!.remove(id);
  }

  _Rec _find(String groupId, String id) {
    for (final r in _recs) {
      if (r.id == id && (r.isSystem || r.groupId == groupId)) return r;
    }
    throw const CategoryNotFoundFailure('Category not found');
  }

  String _effName(String groupId, _Rec r) =>
      (r.isSystem ? _ov(groupId, r.id)?.displayName : null) ?? r.name;

  Category _view(String groupId, _Rec r) {
    final o = r.isSystem ? _ov(groupId, r.id) : null;
    final hide = _ov(groupId, r.id)?.hidden ?? false;
    final kids = _scope(groupId).where((k) => k.parentId == r.id).toList();
    return Category(
      id: r.id,
      parentId: r.parentId,
      type: r.type,
      name: o?.displayName ?? r.name,
      defaultName: r.isSystem ? r.name : null,
      icon: o?.icon ?? r.icon,
      color: o?.color ?? r.color,
      isSystem: r.isSystem,
      hidden: hide,
      archived: r.archived,
      overridden: o != null &&
          (o.displayName != null || o.icon != null || o.color != null),
      sortOrder: r.sortOrder,
      childCount: kids.where((k) => !k.archived).length,
    );
  }

  List<_Rec> _scope(String groupId) => <_Rec>[
        for (final r in _recs)
          if (r.isSystem || r.groupId == groupId) r,
      ];

  int _cmp(String groupId, _Rec a, _Rec b) {
    if (a.isSystem != b.isSystem) return a.isSystem ? -1 : 1;
    if (a.isSystem) return a.sortOrder.compareTo(b.sortOrder);
    final n = _effName(groupId, a)
        .toLowerCase()
        .compareTo(_effName(groupId, b).toLowerCase());
    return n != 0 ? n : a.id.compareTo(b.id);
  }

  @override
  Future<CategoryList> list(
    String groupId, {
    CategoryType? type,
    bool includeHidden = false,
    bool includeArchived = false,
  }) async {
    _enter('list:$groupId');
    _role(groupId);
    bool visible(_Rec r) =>
        (includeArchived || !r.archived) &&
        (includeHidden || !(_ov(groupId, r.id)?.hidden ?? false));
    final scope = _scope(groupId);
    final tops = scope.where((r) => r.parentId == null && visible(r)).toList()
      ..sort((a, b) => _cmp(groupId, a, b));
    Category node(_Rec r) {
      final kids = scope
          .where((k) => k.parentId == r.id && visible(k))
          .toList()
        ..sort((a, b) => _cmp(groupId, a, b));
      final v = _view(groupId, r);
      return Category(
        id: v.id,
        parentId: v.parentId,
        type: v.type,
        name: v.name,
        defaultName: v.defaultName,
        icon: v.icon,
        color: v.color,
        isSystem: v.isSystem,
        hidden: v.hidden,
        archived: v.archived,
        overridden: v.overridden,
        sortOrder: v.sortOrder,
        childCount: v.childCount,
        children: <Category>[for (final k in kids) _view(groupId, k)],
      );
    }

    // A hidden parent takes its children with it.
    return CategoryList(
      categories: <Category>[
        for (final r in tops)
          if (type == null || r.type == type) node(r),
      ],
      counts: <CategoryType, int>{
        for (final t in CategoryType.values)
          t: tops.where((r) => r.type == t).length,
      },
    );
  }

  String _cleanName(String? raw) {
    final n = (raw ?? '').trim();
    if (n.isEmpty || n.runes.length > 100) {
      throw const CategoryValidationFailure(
          'Name must be between 1 and 100 characters');
    }
    return n;
  }

  void _checkIcon(String? icon) {
    if (icon != null && icon.isNotEmpty && categoryIconOption(icon) == null) {
      throw const CategoryValidationFailure('Unknown icon');
    }
  }

  void _checkColor(String? color) {
    if (color != null && color.isNotEmpty && !isStrictHexColor(color)) {
      throw const CategoryValidationFailure('Colour must look like #RRGGBB');
    }
  }

  void _checkUnique(String groupId, String name, String? parentId,
      CategoryType type, String? exceptId) {
    final lower = name.toLowerCase();
    for (final r in _scope(groupId)) {
      if (r.id == exceptId ||
          r.archived ||
          r.parentId != parentId ||
          r.type != type) {
        continue;
      }
      final names = <String>{
        _effName(groupId, r).toLowerCase(),
        if (r.isSystem) r.name.toLowerCase(),
      };
      if (names.contains(lower)) {
        throw CategoryConflictFailure(
            "A category named '$name' already exists here");
      }
    }
  }

  @override
  Future<Category> create(
    String groupId, {
    required String name,
    required CategoryType type,
    String? parentId,
    String? icon,
    String? color,
  }) async {
    _enter('create:$groupId:$name:${type.apiValue}:${parentId ?? '-'}');
    _writer(groupId);
    final clean = _cleanName(name);
    _checkIcon(icon);
    _checkColor(color);
    if (parentId != null) {
      final _Rec p;
      try {
        p = _find(groupId, parentId);
      } on CategoryNotFoundFailure {
        throw const CategoryNotFoundFailure('Parent category not found');
      }
      if (p.parentId != null) {
        throw const CategoryValidationFailure(
            'Sub-categories cannot have their own sub-categories (two levels only)');
      }
      if (p.type != type) {
        throw const CategoryValidationFailure(
            'A sub-category must have the same type as its parent');
      }
      if (p.archived) {
        throw const CategoryConflictFailure('The parent category is archived');
      }
    }
    _checkUnique(groupId, clean, parentId, type, null);
    final r = _Rec(
      id: 'c-new-${++_seq}',
      groupId: groupId,
      type: type,
      name: clean,
      parentId: parentId,
      icon: icon == null || icon.isEmpty ? null : icon,
      color: color == null || color.isEmpty ? null : color.toUpperCase(),
    );
    _recs.add(r);
    return _view(groupId, r);
  }

  @override
  Future<Category> update(
    String groupId,
    String id, {
    String? name,
    String? displayName,
    String? icon,
    String? color,
    String? parentId,
    bool makeTopLevel = false,
  }) async {
    _enter('update:$groupId:$id');
    _writer(groupId);
    final r = _find(groupId, id);
    if (name == null &&
        displayName == null &&
        icon == null &&
        color == null &&
        parentId == null &&
        !makeTopLevel) {
      throw const CategoryValidationFailure('Nothing to update');
    }
    _checkIcon(icon);
    _checkColor(color);
    if (r.isSystem) {
      if (name != null || parentId != null || makeTopLevel) {
        throw const CategoryValidationFailure(
            'System categories can only be renamed for your group (displayName), re-iconed or re-coloured');
      }
      final o = _ovFor(groupId, id);
      if (displayName != null) {
        if (displayName.trim().isEmpty) {
          o.displayName = null;
        } else {
          final clean = _cleanName(displayName);
          _checkUnique(groupId, clean, r.parentId, r.type, id);
          o.displayName = clean;
        }
      }
      if (icon != null) o.icon = icon.isEmpty ? null : icon;
      if (color != null) o.color = color.isEmpty ? null : color.toUpperCase();
      _tidy(groupId, id);
      return _view(groupId, r);
    }
    if (displayName != null) {
      throw const CategoryValidationFailure(
          'displayName is only for system categories');
    }
    if (r.archived) {
      throw const CategoryConflictFailure(
          'This category is archived. Restore it first');
    }
    if (name != null) {
      final clean = _cleanName(name);
      _checkUnique(groupId, clean, r.parentId, r.type, id);
      r.name = clean;
    }
    if (icon != null) r.icon = icon.isEmpty ? null : icon;
    if (color != null) r.color = color.isEmpty ? null : color.toUpperCase();
    if (makeTopLevel) r.parentId = null;
    return _view(groupId, r);
  }

  Future<Category> _hidden(String groupId, String id, bool hide) async {
    _writer(groupId);
    final r = _find(groupId, id);
    _ovFor(groupId, id).hidden = hide;
    _tidy(groupId, id);
    return _view(groupId, r);
  }

  @override
  Future<Category> hide(String groupId, String id) async {
    _enter('hide:$groupId:$id');
    return _hidden(groupId, id, true);
  }

  @override
  Future<Category> unhide(String groupId, String id) async {
    _enter('unhide:$groupId:$id');
    return _hidden(groupId, id, false);
  }

  @override
  Future<Category> archive(String groupId, String id) async {
    _enter('archive:$groupId:$id');
    _writer(groupId);
    final r = _find(groupId, id);
    if (r.isSystem) {
      throw const CategoryConflictFailure(
          'System categories cannot be archived. Hide them instead');
    }
    if (_scope(groupId).any((k) => k.parentId == id && !k.archived)) {
      throw const CategoryConflictFailure(
          'This category has sub-categories. Archive or move them first');
    }
    r.archived = true;
    return _view(groupId, r);
  }

  @override
  Future<Category> restore(String groupId, String id) async {
    _enter('restore:$groupId:$id');
    _writer(groupId);
    final r = _find(groupId, id);
    if (r.isSystem) {
      throw const CategoryConflictFailure(
          'System categories cannot be restored');
    }
    final pid = r.parentId;
    if (pid != null && _find(groupId, pid).archived) {
      throw const CategoryConflictFailure(
          'The parent category is archived. Restore it first');
    }
    _checkUnique(groupId, r.name, r.parentId, r.type, id);
    r.archived = false;
    return _view(groupId, r);
  }

  @override
  Future<void> delete(String groupId, String id) async {
    _enter('delete:$groupId:$id');
    _writer(groupId);
    final r = _find(groupId, id);
    if (r.isSystem) {
      throw const CategoryConflictFailure(
          'System categories cannot be deleted. Hide them instead');
    }
    if (_scope(groupId).any((k) => k.parentId == id)) {
      throw const CategoryConflictFailure(
          'This category has sub-categories. Delete or move them first');
    }
    if (inUse.contains(id)) {
      throw const CategoryConflictFailure(
          'This category is used by transactions, budgets or plans. Archive it instead');
    }
    _recs.remove(r);
    for (final m in _overrides.values) {
      m.remove(id);
    }
  }
}

/// Roles that match `mockGroups()`: every kind of role in one place.
Map<String, GroupRole> mockCategoryRoles() => <String, GroupRole>{
      'g-personal': GroupRole.admin,
      'g-family': GroupRole.admin,
      'g-business': GroupRole.editor,
      'g-flat': GroupRole.viewer,
    };
