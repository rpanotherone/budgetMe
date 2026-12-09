import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/features/notifications/application/notifications_providers.dart';
import 'package:spenticals/features/notifications/data/notification_store.dart';
import 'package:spenticals/features/notifications/data/notifications_repository.dart';

class MemoryNotificationStore implements NotificationStore {
  final Set<String> read = <String>{};
  final List<LoggedEvent> logged = <LoggedEvent>[];

  @override
  Future<Set<String>> readIds(String scope) async => read;

  @override
  Future<void> markRead(String scope, Iterable<String> ids) async => read.addAll(ids);

  @override
  Future<List<LoggedEvent>> events(String scope) async => logged;

  @override
  Future<void> addEvent(String scope, LoggedEvent event) async => logged.add(event);
}

/// Two budget alerts and one recurring notice, unread until marked read.
class FakeNotificationsRepository implements NotificationsRepository {
  FakeNotificationsRepository(this.store);

  final MemoryNotificationStore store;

  @override
  Future<List<AppNotification>> recent() async {
    AppNotification n(String id, NotificationKind kind, String title, String body) => AppNotification(
        id: id, kind: kind, title: title, body: body, at: DateTime(2026, 11, 28), unread: !store.read.contains(id));
    return <AppNotification>[
      n('a', NotificationKind.budget, 'Food is at 92%', '₹4,600 of ₹5,000 used.'),
      n('b', NotificationKind.budget, 'Groceries is at 80%', '₹8,000 of ₹10,000 used.'),
      n('c', NotificationKind.recurring, '1 recurring item added', 'See them in Activity.'),
    ];
  }
}

List<Override> notificationsOverrides() {
  final store = MemoryNotificationStore();
  return <Override>[
    notificationStoreProvider.overrideWithValue(store),
    notificationsRepositoryProvider.overrideWith((ref) => FakeNotificationsRepository(store)),
  ];
}
