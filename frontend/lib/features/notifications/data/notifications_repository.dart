import 'package:flutter/material.dart';

/// What kind of notice this is.
enum NotificationKind { budget, loan, group, report, recurring }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.at,
    required this.unread,
  });

  /// Stable: the same alert keeps its id, so "read" survives a restart.
  final String id;
  final NotificationKind kind;
  final String title;
  final String body;
  final DateTime at;
  final bool unread;

  IconData get icon => switch (kind) {
        NotificationKind.budget => Icons.warning_amber_rounded,
        NotificationKind.loan => Icons.currency_rupee_rounded,
        NotificationKind.group => Icons.groups_rounded,
        NotificationKind.report => Icons.check_rounded,
        NotificationKind.recurring => Icons.event_repeat_rounded,
      };

  String get tag => switch (kind) {
        NotificationKind.budget => 'Alert',
        NotificationKind.loan => 'Reminder',
        NotificationKind.group => 'Group',
        NotificationKind.report => 'Report',
        NotificationKind.recurring => 'Recurring',
      };
}

abstract class NotificationsRepository {
  Future<List<AppNotification>> recent();
}

/// Kept for tests of screens that only need some data.
class MockNotificationsRepository implements NotificationsRepository {
  const MockNotificationsRepository();

  @override
  Future<List<AppNotification>> recent() async => <AppNotification>[
        AppNotification(
            id: 'm1',
            kind: NotificationKind.budget,
            title: 'Food is at 92%',
            body: '₹4,600 of ₹5,000 used.',
            at: DateTime(2026, 11, 15, 9, 50),
            unread: true),
        AppNotification(
            id: 'm2',
            kind: NotificationKind.recurring,
            title: 'Rent added',
            body: '₹15,000 was added to Activity.',
            at: DateTime(2026, 11, 1, 6),
            unread: false),
      ];
}
