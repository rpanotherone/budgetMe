import 'package:spenticals/core/offline/offline_cache.dart';

enum OutboxAction { create, update, delete }

/// A change made without a connection, waiting to be sent. [key] identifies it, and is the Idempotency-Key of a
/// create (sending it twice makes one entry).
class OutboxItem {
  const OutboxItem({
    required this.key,
    required this.action,
    required this.groupId,
    required this.atMs,
    required this.label,
    this.transactionId,
    this.fields = const <String, dynamic>{},
    this.error,
  });

  factory OutboxItem.fromJson(Map<String, dynamic> j) => OutboxItem(
        key: j['key'] as String,
        action: OutboxAction.values.byName(j['action'] as String),
        groupId: j['groupId'] as String,
        atMs: (j['at'] as num).toInt(),
        label: j['label'] as String,
        transactionId: j['transactionId'] as String?,
        fields: (j['fields'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
        error: j['error'] as String?,
      );

  final String key;
  final OutboxAction action;
  final String groupId;
  final int atMs;
  final String label;
  final String? transactionId;
  final Map<String, dynamic> fields;

  /// Why the server refused it. Such an item is not sent again; the person reads it and discards it.
  final String? error;

  OutboxItem copyWith({Map<String, dynamic>? fields, String? label, String? error}) => OutboxItem(
        key: key,
        action: action,
        groupId: groupId,
        atMs: atMs,
        label: label ?? this.label,
        transactionId: transactionId,
        fields: fields ?? this.fields,
        error: error ?? this.error,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'key': key,
        'action': action.name,
        'groupId': groupId,
        'at': atMs,
        'label': label,
        'transactionId': transactionId,
        'fields': fields,
        'error': error,
      };
}

/// The queue of one profile, oldest first. Changes are applied one after another, so two writers cannot lose an item.
class Outbox {
  Outbox(this._cache, this.scope, {this.onChanged});

  final OfflineCache _cache;
  final String scope;
  final void Function()? onChanged;

  static final Map<String, Future<void>> _locks = <String, Future<void>>{};

  Future<List<OutboxItem>> items() async {
    final raw = await _cache.read(scope, 'outbox');
    if (raw is! List) return const <OutboxItem>[];
    return <OutboxItem>[for (final j in raw) OutboxItem.fromJson(j as Map<String, dynamic>)];
  }

  Future<void> add(OutboxItem item) => _change((all) => all..add(item));

  Future<void> remove(String key) => _change((all) => all..removeWhere((i) => i.key == key));

  Future<void> replace(OutboxItem item) =>
      _change((all) => <OutboxItem>[for (final i in all) i.key == item.key ? item : i]);

  Future<void> _change(List<OutboxItem> Function(List<OutboxItem>) edit) {
    final next = (_locks[scope] ?? Future<void>.value()).then((_) async {
      final all = edit(<OutboxItem>[...await items()]);
      await _cache.save(scope, 'outbox', <Object?>[for (final i in all) i.toJson()]);
      onChanged?.call();
    });
    _locks[scope] = next.catchError((Object _) {});
    return next;
  }
}
