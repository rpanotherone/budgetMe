import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:flutter/material.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BmScreen(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          const _NotificationsHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                          child: Text('UNREAD', style: context.bmText.caption)),
                      BmPill(label: '3 new', color: context.bm.accent),
                    ],
                  ),
                  SizedBox(height: 12),
                  _NotificationCard(
                    icon: Icons.warning_amber_rounded,
                    color: context.bm.danger,
                    tag: 'Alert',
                    title: 'Budget Alert - Dining',
                    body:
                        'You have spent ₹9,200 (92%) of your ₹10,000 Dining budget this month.',
                    meta: '2 hours ago | Push + WhatsApp',
                    actions: true,
                  ),
                  SizedBox(height: 10),
                  _NotificationCard(
                    icon: Icons.auto_awesome_rounded,
                    color: context.bm.amber,
                    tag: 'Insight',
                    title: 'AI Insight',
                    body:
                        'You spend 38% more on weekends. Setting a ₹1,500 daily weekend cap could save ₹2,400/month.',
                    meta: '5 hours ago | Push',
                  ),
                  SizedBox(height: 10),
                  _NotificationCard(
                    icon: Icons.event_available_rounded,
                    color: context.bm.accent,
                    tag: 'Reminder',
                    title: 'EMI Due in 3 Days',
                    body: 'Your loan repayment reminder is coming up soon.',
                    meta: 'Yesterday | Email',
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

class _NotificationsHeader extends StatelessWidget {
  const _NotificationsHeader();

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
              BmIconAction(
                icon: Icons.settings_rounded,
                tooltip: 'Notification settings',
                onPressed: comingSoon(context, 'Notification settings'),
              ),
              TextButton(
                onPressed: comingSoon(context, 'Mark all read'),
                child: Text('Mark all read',
                    style: TextStyle(
                        color: context.bm.accent,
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
                children: const <Widget>[
                  _Tab(label: 'All', selected: true),
                  _Tab(label: 'Alerts'),
                  _Tab(label: 'Insights'),
                  _Tab(label: 'System'),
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
  const _Tab({required this.label, this.selected = false});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        selected: selected,
        child: BmTap(
          label: '$label notifications',
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap:
              selected ? null : () => showComingSoon(context, '$label filter'),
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
                color: selected ? context.bm.onBrand : context.bm.textTertiary,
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
    this.actions = false,
  });

  final IconData icon;
  final Color color;
  final String tag;
  final String title;
  final String body;
  final String meta;
  final bool actions;

  @override
  Widget build(BuildContext context) {
    return BmCard(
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
          if (actions)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Row(
                children: const <Widget>[
                  Expanded(
                      child: BmComingSoonButton(
                          label: 'View budget',
                          variant: BmButtonVariant.danger)),
                  SizedBox(width: 8),
                  Expanded(
                      child: BmComingSoonButton(
                          label: 'Dismiss',
                          variant: BmButtonVariant.secondary)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
