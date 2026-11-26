import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// v2 notifications (design/v2/Notifications). No notifications backend exists yet; the mock serves design data.
enum NotificationKind { budget, loan, group, report }

class AppNotification {
  const AppNotification({
    required this.kind,
    required this.title,
    required this.body,
    required this.when,
    required this.unread,
  });

  final NotificationKind kind;
  final String title;
  final String body;
  final String when;
  final bool unread;

  IconData get icon => switch (kind) {
        NotificationKind.budget => Icons.warning_amber_rounded,
        NotificationKind.loan => Icons.currency_rupee_rounded,
        NotificationKind.group => Icons.groups_rounded,
        NotificationKind.report => Icons.check_rounded,
      };

  String get tag => switch (kind) {
        NotificationKind.budget => 'Alert',
        NotificationKind.loan => 'Reminder',
        NotificationKind.group => 'Group',
        NotificationKind.report => 'Report',
      };
}

abstract class NotificationsRepository {
  Future<List<AppNotification>> recent();
}

class MockNotificationsRepository implements NotificationsRepository {
  const MockNotificationsRepository();

  @override
  Future<List<AppNotification>> recent() async => const <AppNotification>[
        AppNotification(
            kind: NotificationKind.budget,
            title: 'Food is at 92%',
            body: '₹4,600 of ₹5,000 used. 4 days left this month.',
            when: '10 min ago',
            unread: true),
        AppNotification(
            kind: NotificationKind.budget,
            title: 'Groceries crossed 80%',
            body: 'You set an alert at 80% for this envelope.',
            when: '2 h ago',
            unread: true),
        AppNotification(
            kind: NotificationKind.loan,
            title: 'Rent EMI due tomorrow',
            body: 'HDFC home loan · ₹15,000 on 27 Nov.',
            when: '5 h ago',
            unread: true),
        AppNotification(
            kind: NotificationKind.group,
            title: 'Riya added an expense',
            body: 'Goa trip · Dinner ₹3,600 · your share ₹900.',
            when: 'Yesterday',
            unread: false),
        AppNotification(
            kind: NotificationKind.report,
            title: 'October report is ready',
            body: 'You saved ₹6,200 more than September.',
            when: '1 Nov',
            unread: false),
      ];
}

final Provider<NotificationsRepository> notificationsRepositoryProvider =
    Provider<NotificationsRepository>(
        (ref) => const MockNotificationsRepository());

final FutureProvider<List<AppNotification>> notificationsProvider =
    FutureProvider<List<AppNotification>>(
        (ref) => ref.watch(notificationsRepositoryProvider).recent());
