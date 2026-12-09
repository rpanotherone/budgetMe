import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/notifications/application/notifications_providers.dart';
import 'package:spenticals/features/notifications/data/notifications_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Notifications (design/v2/Notifications): filter tabs (All · N new / Budget alerts / Groups), unread items
/// highlighted, Mark all read. Alerts come from the current budget; read state is kept on the phone.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  int _tab = 0;

  bool _matches(AppNotification n) => switch (_tab) {
        1 => n.kind == NotificationKind.budget,
        2 => n.kind == NotificationKind.recurring,
        _ => true,
      };

  Color _tone(BuildContext context, NotificationKind k) => switch (k) {
        NotificationKind.budget => context.bm.amber,
        NotificationKind.loan => context.bm.danger,
        NotificationKind.group => context.bm.accent,
        NotificationKind.report => context.bm.success,
        NotificationKind.recurring => context.bm.accent,
      };

  Future<void> _markAllRead(List<AppNotification> all) async {
    await ref
        .read(notificationStoreProvider)
        .markRead(ref.read(notificationScopeProvider), all.map((n) => n.id));
    ref.invalidate(notificationsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(notificationsProvider);
    final now = ref.watch(clockProvider)();
    final all = items.valueOrNull ?? const <AppNotification>[];
    final unread = all.where((n) => n.unread).length;
    return BmScreen(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          _NotificationsHeader(
            tabs: <String>[
              unread > 0 ? 'All · $unread new' : 'All',
              'Budget alerts',
              'Recurring',
            ],
            selected: _tab,
            onTab: (i) => setState(() => _tab = i),
            onMarkAllRead: unread == 0 ? null : () => _markAllRead(all),
          ),
          Expanded(
            child: AsyncValueView<List<AppNotification>>(
              value: items,
              onRetry: () => ref.invalidate(notificationsProvider),
              data: (list) {
                final shown = list.where(_matches).toList();
                if (shown.isEmpty) {
                  return const BmEmptyState(
                    title: 'Nothing to tell you yet',
                    message: 'Budget alerts and recurring items will show up here.',
                    icon: Icons.notifications_none_rounded,
                  );
                }
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    for (var i = 0; i < shown.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 10),
                      _NotificationCard(
                        icon: shown[i].icon,
                        color: _tone(context, shown[i].kind),
                        tag: shown[i].tag,
                        title: shown[i].title,
                        body: shown[i].body,
                        meta: relativeDayLabel(shown[i].at, now),
                        unread: shown[i].unread,
                        onViewBudget: shown[i].kind == NotificationKind.budget
                            ? () => context.push('/budget-plan')
                            : null,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationsHeader extends StatelessWidget {
  const _NotificationsHeader({
    required this.tabs,
    required this.selected,
    required this.onTab,
    required this.onMarkAllRead,
  });

  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onTab;
  final VoidCallback? onMarkAllRead;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.surface,
        border: Border(bottom: BorderSide(color: context.bm.border)),
      ),
      child: Column(
        children: <Widget>[
          BmPageHeader(
            title: 'Notifications',
            showBack: true,
            bordered: false,
            actions: <Widget>[
              TextButton(
                onPressed: onMarkAllRead,
                child: Text('Mark all read',
                    style: TextStyle(
                        color: context.bm.accentText,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.bm.field,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: <Widget>[
                  for (var i = 0; i < tabs.length; i++)
                    _Tab(
                      label: tabs[i],
                      selected: i == selected,
                      onTap: () => onTab(i),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.onTap, this.selected = false});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        selected: selected,
        child: BmTap(
          label: '$label notifications',
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? context.bm.brand : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? context.bm.onBrand : context.bm.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.icon,
    required this.color,
    required this.tag,
    required this.title,
    required this.body,
    required this.meta,
    this.onViewBudget,
    this.unread = false,
  });

  /// v2: unread items get the brand tint.
  final bool unread;

  final IconData icon;
  final Color color;
  final String tag;
  final String title;
  final String body;
  final String meta;
  final VoidCallback? onViewBudget;

  @override
  Widget build(BuildContext context) {
    final card = BmCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(icon, color: context.bm.glyphOn(color))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                              child: Text(title,
                                  style: TextStyle(
                                      color: context.bm.textPrimary,
                                      fontWeight: FontWeight.w900))),
                          BmPill(label: tag, color: color),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(body, style: context.bmText.caption),
                      const SizedBox(height: 6),
                      Text(meta, style: context.bmText.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (onViewBudget != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: BmButton(
                  label: 'View budget', variant: BmButtonVariant.secondary, onPressed: onViewBudget),
            ),
        ],
      ),
    );
    if (!unread) return card;
    return Semantics(
      label: 'Unread',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.bm.brandContainer,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: card,
      ),
    );
  }
}
