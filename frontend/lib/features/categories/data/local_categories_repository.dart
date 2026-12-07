import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:drift/drift.dart';

/// Icon keys the backend accepts (`CategoryIcons.KEYS`).
const List<String> localCategoryIcons = <String>[
  'restaurant', 'delivery_dining', 'shopping_cart', 'directions_car', 'monitor_heart', 'home', //
  'business', 'flight', 'tv', 'menu_book', 'paid', 'card_giftcard',
  'local_cafe', 'music_note', 'bolt', 'local_hospital', 'local_gas_station', 'sports_soccer',
];

const String _notFound = 'Category not found';
const String _parentNotFound = 'Parent category not found';
const String _depth =
    'Sub-categories cannot have their own sub-categories (two levels only)';
const String _parentType = 'A sub-category must have the same type as its parent';
const String _ownParent = 'A category cannot be its own parent';
const String _parentArchived = 'The parent category is archived. Restore it first';
const String _hasChildrenMove =
    'A category with sub-categories cannot become a sub-category. Move or delete its sub-categories first';
const String _systemEdit =
    'System categories can only be customised with displayName, icon and color (for this group only)';
const String _customDisplayName = 'displayName is only for system categories; use name';
const String _nothing = 'Provide a field to update';
const String _bothParentTop = 'Send either parentId or makeTopLevel, not both';
const String _systemArchive = 'System categories cannot be archived. Hide them instead';
const String _systemDelete = 'System categories cannot be deleted. Hide them instead';
const String _archivedEdit = 'This category is archived. Restore it before editing it';
const String _activeChildren =
    'This category still has sub-categories. Archive or move them first';
const String _deleteChildren = 'This category has sub-categories. Delete or move them first';
const String _inUse =
    'This category is used by transactions, budgets or plans and cannot be deleted. Archive it instead';

final RegExp _hex = RegExp(r'^#[0-9A-Fa-f]{6}$');

bool _isClear(String? s) => s != null && s.trim().isEmpty;

/// Categories on the device's SQLite database. Business rules are a port of the backend `CategoryServiceImpl`
/// (docs/categories/CATEGORIES_API.md). The local profile owner is ADMIN, so there is no role check.
class LocalCategoriesRepository implements CategoriesRepository {
  LocalCategoriesRepository(this._db);

  final AppDatabase _db;

  Future<String> _group(String groupId) async {
    final own = await _db.groupId();
    if (own != groupId) throw const CategoryNotFoundFailure('Group not found');
    return own;
  }

  String _name(String? raw, String field) {
    try {
      return normalizeName(raw, field);
    } on FormatException catch (e) {
      throw CategoryValidationFailure(e.message);
    }
  }

  String _icon(String raw) {
    if (!localCategoryIcons.contains(raw)) {
      throw CategoryValidationFailure('icon must be one of: ${localCategoryIcons.join(', ')}');
    }
    return raw;
  }

  String _color(String raw) {
    if (!_hex.hasMatch(raw)) {
      throw const CategoryValidationFailure('color must be a #RRGGBB hex value');
    }
    return raw.toUpperCase();
  }

  // ---- read -----------------------------------------------------------------------------------------------------

  Category _toModel(CategoryScope scope, ScopedCategory c, {List<Category>? children}) {
    final childCount =
        scope.all.where((k) => !k.archived && k.parentId == c.id).length;
    return Category(
      id: c.id,
      parentId: c.parentId,
      type: CategoryType.parse(c.row.type),
      name: c.name,
      defaultName: c.isSystem ? c.row.name : null,
      icon: c.icon,
      color: c.color,
      isSystem: c.isSystem,
      hidden: c.hidden,
      archived: c.archived,
      overridden: c.overridden,
      sortOrder: c.row.sortOrder,
      childCount: childCount,
      children: children ?? const <Category>[],
    );
  }

  static int _order(ScopedCategory a, ScopedCategory b) {
    if (a.isSystem != b.isSystem) return a.isSystem ? -1 : 1;
    if (a.isSystem) {
      final s = a.row.sortOrder.compareTo(b.row.sortOrder);
      if (s != 0) return s;
    }
    final n = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return n != 0 ? n : a.id.compareTo(b.id);
  }

  @override
  Future<CategoryList> list(
    String groupId, {
    CategoryType? type,
    bool includeHidden = false,
    bool includeArchived = false,
  }) async {
    await _group(groupId);
    final scope = await CategoryScope.load(_db);
    bool shown(ScopedCategory c) =>
        (includeHidden || !c.hidden) && (includeArchived || !c.archived);
    final parents = scope.all.where((c) => c.parentId == null).toList()..sort(_order);
    final counts = <CategoryType, int>{
      CategoryType.expense: 0,
      CategoryType.income: 0,
    };
    final out = <Category>[];
    for (final p in parents) {
      if (!shown(p)) continue;
      final pt = CategoryType.parse(p.row.type);
      counts[pt] = (counts[pt] ?? 0) + 1;
      if (type != null && pt != type) continue;
      final kids = scope.all.where((k) => k.parentId == p.id && shown(k)).toList()
        ..sort(_order);
      out.add(_toModel(scope, p, children: <Category>[
        for (final k in kids) _toModel(scope, k),
      ]));
    }
    return CategoryList(categories: out, counts: counts);
  }

  // ---- shared rules ---------------------------------------------------------------------------------------------

  ScopedCategory _require(CategoryScope scope, String id) {
    final c = scope.find(id);
    if (c == null) throw const CategoryNotFoundFailure(_notFound);
    return c;
  }

  ScopedCategory _resolveParent(
      CategoryScope scope, String parentId, String type, String? selfId) {
    final p = scope.find(parentId);
    if (p == null) throw const CategoryNotFoundFailure(_parentNotFound);
    if (selfId != null && p.id == selfId) {
      throw const CategoryValidationFailure(_ownParent);
    }
    if (p.parentId != null) throw const CategoryValidationFailure(_depth);
    if (p.row.type != type) throw const CategoryValidationFailure(_parentType);
    if (p.archived) throw const CategoryConflictFailure(_parentArchived);
    return p;
  }

  void _assertNameFree(CategoryScope scope, String? parentId, String type, String name,
      String? excludeId) {
    final key = name.toLowerCase();
    for (final s in scope.all) {
      if (s.id == excludeId || s.archived || s.row.type != type || s.parentId != parentId) {
        continue;
      }
      if (s.name.toLowerCase() == key ||
          (s.isSystem && s.row.name.toLowerCase() == key)) {
        throw CategoryConflictFailure("A category named '$name' already exists here");
      }
    }
  }

  Future<void> _touchCategory(CategoryRow r, CategoriesCompanion c) async {
    await (_db.update(_db.categories)..where((t) => t.id.equals(r.id))).write(
      c.copyWith(
        updatedAt: Value<int>(_db.nowMs()),
        version: Value<int>(r.version + 1),
        dirty: const Value<bool>(true),
      ),
    );
    await _db.logChange('category', r.id, 'update');
  }

  Future<Category> _respond(String id) async {
    final scope = await CategoryScope.load(_db);
    return _toModel(scope, _require(scope, id));
  }

  // ---- create ---------------------------------------------------------------------------------------------------

  @override
  Future<Category> create(
    String groupId, {
    required String name,
    required CategoryType type,
    String? parentId,
    String? icon,
    String? color,
  }) async {
    final group = await _group(groupId);
    final clean = _name(name, 'name');
    final cleanIcon = icon == null ? null : _icon(icon);
    final cleanColor = color == null ? null : _color(color);
    return _db.transaction(() async {
      final scope = await CategoryScope.load(_db);
      ScopedCategory? parent;
      if (parentId != null) parent = _resolveParent(scope, parentId, type.apiValue, null);
      _assertNameFree(scope, parent?.id, type.apiValue, clean, null);
      final id = _db.newId();
      final now = _db.nowMs();
      await _db.into(_db.categories).insert(CategoriesCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            groupId: Value<String?>(group),
            parentId: Value<String?>(parent?.id),
            name: clean,
            icon: Value<String?>(cleanIcon),
            color: Value<String?>(cleanColor),
            type: type.apiValue,
          ));
      await _db.logChange('category', id, 'insert');
      return _respond(id);
    });
  }

  // ---- update ---------------------------------------------------------------------------------------------------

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
    await _group(groupId);
    return _db.transaction(() async {
      final scope = await CategoryScope.load(_db);
      final c = _require(scope, id);
      if (c.isSystem) {
        if (name != null || parentId != null || makeTopLevel) {
          throw const CategoryValidationFailure(_systemEdit);
        }
        if (displayName == null && icon == null && color == null) {
          throw const CategoryValidationFailure(_nothing);
        }
        String? newName = c.setting?.displayName;
        String? newIcon = c.setting?.icon;
        String? newColor = c.setting?.color;
        if (displayName != null) {
          if (_isClear(displayName)) {
            newName = null;
          } else {
            newName = _name(displayName, 'displayName');
            _assertNameFree(scope, c.parentId, c.row.type, newName, c.id);
          }
        }
        if (icon != null) newIcon = _isClear(icon) ? null : _icon(icon);
        if (color != null) newColor = _isClear(color) ? null : _color(color);
        await _saveSetting(c, displayName: newName, icon: newIcon, color: newColor, hidden: c.hidden);
      } else {
        if (displayName != null) {
          throw const CategoryValidationFailure(_customDisplayName);
        }
        if (name == null && icon == null && color == null && parentId == null && !makeTopLevel) {
          throw const CategoryValidationFailure(_nothing);
        }
        if (parentId != null && makeTopLevel) {
          throw const CategoryValidationFailure(_bothParentTop);
        }
        final newName = name == null ? c.row.name : _name(name, 'name');
        final newIcon =
            icon == null ? c.row.icon : (_isClear(icon) ? null : _icon(icon));
        final newColor =
            color == null ? c.row.color : (_isClear(color) ? null : _color(color));
        if (c.archived) throw const CategoryConflictFailure(_archivedEdit);
        String? newParent = c.parentId;
        if (parentId != null) {
          newParent = _resolveParent(scope, parentId, c.row.type, c.id).id;
          if (scope.hasChildren(c.id)) {
            throw const CategoryConflictFailure(_hasChildrenMove);
          }
        } else if (makeTopLevel) {
          newParent = null;
        }
        if (newName != c.row.name || newParent != c.parentId) {
          _assertNameFree(scope, newParent, c.row.type, newName, c.id);
        }
        await _touchCategory(
          c.row,
          CategoriesCompanion(
            name: Value<String>(newName),
            icon: Value<String?>(newIcon),
            color: Value<String?>(newColor),
            parentId: Value<String?>(newParent),
          ),
        );
      }
      return _respond(id);
    });
  }

  /// Writes the group's setting row for [c], or tombstones it when it no longer carries anything.
  Future<void> _saveSetting(ScopedCategory c,
      {String? displayName, String? icon, String? color, required bool hidden}) async {
    final existing = c.setting;
    final empty = displayName == null && icon == null && color == null && !hidden;
    final now = _db.nowMs();
    if (existing == null) {
      if (empty) return;
      final id = _db.newId();
      await _db.into(_db.categorySettings).insert(CategorySettingsCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            groupId: await _db.groupId(),
            categoryId: c.id,
            displayName: Value<String?>(displayName),
            icon: Value<String?>(icon),
            color: Value<String?>(color),
            hidden: Value<bool>(hidden),
          ));
      await _db.logChange('category_setting', id, 'insert');
      return;
    }
    await (_db.update(_db.categorySettings)..where((t) => t.id.equals(existing.id))).write(
      CategorySettingsCompanion(
        displayName: Value<String?>(displayName),
        icon: Value<String?>(icon),
        color: Value<String?>(color),
        hidden: Value<bool>(hidden),
        updatedAt: Value<int>(now),
        version: Value<int>(existing.version + 1),
        dirty: const Value<bool>(true),
        deletedAt: Value<int?>(empty ? now : null),
      ),
    );
    await _db.logChange('category_setting', existing.id, empty ? 'delete' : 'update');
  }

  // ---- hide / archive / delete ----------------------------------------------------------------------------------

  Future<Category> _setHidden(String groupId, String id, bool hidden) async {
    await _group(groupId);
    return _db.transaction(() async {
      final scope = await CategoryScope.load(_db);
      final c = _require(scope, id);
      if (c.setting == null && !hidden) return _toModel(scope, c);
      await _saveSetting(c,
          displayName: c.setting?.displayName,
          icon: c.setting?.icon,
          color: c.setting?.color,
          hidden: hidden);
      return _respond(id);
    });
  }

  @override
  Future<Category> hide(String groupId, String id) => _setHidden(groupId, id, true);

  @override
  Future<Category> unhide(String groupId, String id) => _setHidden(groupId, id, false);

  @override
  Future<Category> archive(String groupId, String id) async {
    await _group(groupId);
    return _db.transaction(() async {
      final scope = await CategoryScope.load(_db);
      final c = _require(scope, id);
      if (c.isSystem) throw const CategoryConflictFailure(_systemArchive);
      if (!c.archived) {
        if (scope.hasActiveChildren(c.id)) {
          throw const CategoryConflictFailure(_activeChildren);
        }
        await _touchCategory(
            c.row, CategoriesCompanion(archivedAt: Value<int?>(_db.nowMs())));
      }
      return _respond(id);
    });
  }

  @override
  Future<Category> restore(String groupId, String id) async {
    await _group(groupId);
    return _db.transaction(() async {
      final scope = await CategoryScope.load(_db);
      final c = _require(scope, id);
      if (c.isSystem) throw const CategoryConflictFailure(_systemArchive);
      if (c.archived) {
        final parent = scope.find(c.parentId);
        if (parent != null && parent.archived) {
          throw const CategoryConflictFailure(_parentArchived);
        }
        _assertNameFree(scope, c.parentId, c.row.type, c.row.name, c.id);
        await _touchCategory(c.row, const CategoriesCompanion(archivedAt: Value<int?>(null)));
      }
      return _respond(id);
    });
  }

  /// Any live transaction, allocation or plan that points at [id] (the backend counts every row, including
  /// soft-deleted transactions, so a category that ever had data can only be archived).
  Future<bool> _isInUse(String id) async {
    final t = await _db.customSelect(
        'SELECT 1 FROM transactions WHERE category_id = ? LIMIT 1',
        variables: <Variable>[Variable<String>(id)]).get();
    if (t.isNotEmpty) return true;
    final a = await _db.customSelect(
        'SELECT 1 FROM budget_allocations WHERE category_id = ? AND deleted_at IS NULL LIMIT 1',
        variables: <Variable>[Variable<String>(id)]).get();
    return a.isNotEmpty;
  }

  @override
  Future<void> delete(String groupId, String id) async {
    await _group(groupId);
    await _db.transaction(() async {
      final scope = await CategoryScope.load(_db);
      final c = _require(scope, id);
      if (c.isSystem) throw const CategoryConflictFailure(_systemDelete);
      if (scope.hasChildren(c.id)) throw const CategoryConflictFailure(_deleteChildren);
      if (await _isInUse(c.id)) throw const CategoryConflictFailure(_inUse);
      if (c.setting != null) {
        await _saveSetting(c, hidden: false); // tombstones the empty setting
      }
      final now = _db.nowMs();
      await (_db.update(_db.categories)..where((t) => t.id.equals(c.id))).write(
        CategoriesCompanion(
          deletedAt: Value<int?>(now),
          updatedAt: Value<int>(now),
          version: Value<int>(c.row.version + 1),
          dirty: const Value<bool>(true),
        ),
      );
      await _db.logChange('category', c.id, 'delete');
    });
  }
}
