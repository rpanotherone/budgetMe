import 'dart:convert';

import 'package:spenticals/core/local/db/app_database.dart';

/// Who is using the device: the profile owner (ADMIN of the personal group).
class LocalIdentity {
  const LocalIdentity({required this.userId, required this.userName});

  final String userId;
  final String userName;
}

/// `YYYY-MM-DD`.
String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDay(String s) => DateTime(
    int.parse(s.substring(0, 4)), int.parse(s.substring(5, 7)), int.parse(s.substring(8, 10)));

/// First and last day of a month as ISO text.
String monthStart(int year, int month) => isoDay(DateTime(year, month, 1));
String monthEnd(int year, int month) => isoDay(DateTime(year, month + 1, 0));

bool _visible(int cp) {
  if (cp <= 0x20 || (cp >= 0x7f && cp <= 0xa0) || cp == 0xad) return false;
  if (cp == 0x1680 || (cp >= 0x2000 && cp <= 0x200f)) return false;
  if (cp >= 0x2028 && cp <= 0x202f) return false;
  if (cp == 0x205f || (cp >= 0x2060 && cp <= 0x2064) || cp == 0x3000 || cp == 0xfeff) {
    return false;
  }
  return true;
}

/// Port of the backend `NameRules.normalize` (trim invisible edges, no control characters, 1..100 code points,
/// at most 400 UTF-8 bytes). Returns the cleaned name or throws a [FormatException] carrying the backend message.
/// (Unicode NFC normalisation is not available in core Dart and is skipped.)
String normalizeName(String? raw, String field) {
  if (raw == null) throw FormatException('$field must not be blank');
  final cps = raw.runes.toList();
  var s = 0;
  var e = cps.length;
  while (s < e && !_visible(cps[s])) {
    s++;
  }
  while (e > s && !_visible(cps[e - 1])) {
    e--;
  }
  final kept = cps.sublist(s, e);
  if (kept.isEmpty) throw FormatException('$field must not be blank');
  if (kept.any((c) => c < 0x20 || (c >= 0x7f && c <= 0x9f))) {
    throw FormatException('$field contains invalid characters');
  }
  final name = String.fromCharCodes(kept);
  if (kept.length > 100 || utf8.encode(name).length > 400) {
    throw FormatException('$field size must be between 0 and 100');
  }
  return name;
}

/// A category with the group's overrides applied. Mirrors `CategoryMapper`.
class ScopedCategory {
  const ScopedCategory(this.row, this.setting);

  final CategoryRow row;
  final CategorySettingRow? setting;

  String get id => row.id;
  String? get parentId => row.parentId;
  bool get isSystem => row.isSystem;
  bool get archived => row.archivedAt != null;
  bool get hidden => setting?.hidden ?? false;
  bool get isExpense => row.type == 'EXPENSE';

  String get name =>
      isSystem && setting?.displayName != null ? setting!.displayName! : row.name;
  String? get icon => isSystem && setting?.icon != null ? setting!.icon : row.icon;
  String? get color => isSystem && setting?.color != null ? setting!.color : row.color;
  bool get overridden =>
      isSystem &&
      setting != null &&
      (setting!.displayName != null || setting!.icon != null || setting!.color != null);
}

/// The categories a group can see (system plus its own, live rows) with overrides. Mirrors `CategoryScopeLoader`.
class CategoryScope {
  CategoryScope._(this.all, this.byId, this.settings);

  static Future<CategoryScope> load(AppDatabase db) async {
    final rows = await (db.select(db.categories)..where((c) => c.deletedAt.isNull())).get();
    final sets =
        await (db.select(db.categorySettings)..where((s) => s.deletedAt.isNull())).get();
    final byCat = <String, CategorySettingRow>{for (final s in sets) s.categoryId: s};
    final all = <ScopedCategory>[for (final r in rows) ScopedCategory(r, byCat[r.id])];
    return CategoryScope._(all, <String, ScopedCategory>{for (final c in all) c.id: c}, byCat);
  }

  final List<ScopedCategory> all;
  final Map<String, ScopedCategory> byId;
  final Map<String, CategorySettingRow> settings;

  ScopedCategory? find(String? id) => id == null ? null : byId[id];

  /// Hidden itself, or under a hidden parent (`AllocationMapper.isHidden`).
  bool isHiddenDeep(ScopedCategory c) {
    if (c.hidden) return true;
    final p = find(c.parentId);
    return p != null && p.hidden;
  }

  /// The category and its direct children (a filter by a parent includes its sub-categories).
  List<String> idsWithChildren(String id) => <String>[
        for (final c in all)
          if (c.id == id || c.parentId == id) c.id,
      ];

  bool hasChildren(String id) => all.any((c) => c.parentId == id);
  bool hasActiveChildren(String id) => all.any((c) => !c.archived && c.parentId == id);
}
