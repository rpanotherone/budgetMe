import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';

class SyncStatusPage extends StatelessWidget {
  const SyncStatusPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BmScreen(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          const _OfflineBanner(),
          const BmPageHeader(title: 'Sync & backup', showBack: true),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: const <Widget>[
                  _OfflineStatusCard(),
                  SizedBox(height: 12),
                  _PendingQueueCard(),
                  SizedBox(height: 12),
                  _SyncHistoryCard(),
                  SizedBox(height: 12),
                  BmComingSoonButton(
                      label: 'Sync when online',
                      variant: BmButtonVariant.secondary,
                      icon: Icons.refresh_rounded),
                  SizedBox(height: 12),
                  _ConflictCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatefulWidget {
  const _OfflineBanner();

  @override
  State<_OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<_OfflineBanner> {
  bool _visible = true;

  @override
  Widget build(BuildContext context) {
    if (!_visible) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      color: context.bm.amber.withValues(alpha: 0.15),
      child: Row(
        children: <Widget>[
          Icon(Icons.wifi_off_rounded, color: context.bm.amberText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('You are offline',
                    style: TextStyle(
                        color: context.bm.amberText,
                        fontWeight: FontWeight.w900)),
                Text('Changes saved locally. Will sync when online.',
                    style: context.bmText.caption),
              ],
            ),
          ),
          BmIconAction(
            icon: Icons.close_rounded,
            tooltip: 'Dismiss offline banner',
            color: context.bm.amberText.withValues(alpha: 0.8),
            onPressed: () => setState(() => _visible = false),
          ),
        ],
      ),
    );
  }
}

class _OfflineStatusCard extends StatelessWidget {
  const _OfflineStatusCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.amber.withValues(alpha: 0.1),
        border: Border.all(color: context.bm.amber.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.all(18),
        child: Column(
          children: <Widget>[
            CircleAvatar(
              radius: 26,
              backgroundColor: context.bm.amber.withValues(alpha: 0.2),
              child: Icon(Icons.cloud_off_rounded, color: context.bm.amberText),
            ),
            SizedBox(height: 10),
            Text('Offline Mode',
                style: TextStyle(
                    color: context.bm.amberText,
                    fontSize: 16,
                    fontWeight: FontWeight.w900)),
            SizedBox(height: 4),
            Text('Last synced: Today, 2:14 PM', style: context.bmText.caption),
          ],
        ),
      ),
    );
  }
}

class _PendingQueueCard extends StatelessWidget {
  const _PendingQueueCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                  child: Text('Pending to sync',
                      style: context.bmText.sectionTitle)),
              BmPill(label: '4 changes', color: context.bm.amber),
            ],
          ),
          SizedBox(height: 10),
          _SyncRow(
              icon: Icons.add_rounded,
              text: 'Added expense - Pizza Palace ₹680',
              time: 'Just now'),
          _SyncRow(
              icon: Icons.edit_rounded,
              text: 'Edited allocation - Dining ₹10,000',
              time: '3 min ago'),
          _SyncRow(
              icon: Icons.add_rounded,
              text: 'Added expense - Auto fuel ₹2,100',
              time: '12 min ago'),
          _SyncRow(
              icon: Icons.delete_rounded,
              text: 'Deleted transaction - Duplicate entry',
              time: '18 min ago',
              last: true),
        ],
      ),
    );
  }
}

class _SyncRow extends StatelessWidget {
  const _SyncRow(
      {required this.icon,
      required this.text,
      required this.time,
      this.last = false});

  final IconData icon;
  final String text;
  final String time;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
          border: last
              ? null
              : Border(bottom: BorderSide(color: context.bm.border))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            CircleAvatar(radius: 4, backgroundColor: context.bm.amber),
            const SizedBox(width: 10),
            Icon(icon, color: context.bm.textSecondary, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: context.bmText.caption)),
            Text(time, style: context.bmText.caption),
          ],
        ),
      ),
    );
  }
}

class _SyncHistoryCard extends StatelessWidget {
  const _SyncHistoryCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Sync history', style: context.bmText.sectionTitle),
          SizedBox(height: 8),
          _HistoryRow(
              icon: Icons.check_rounded,
              color: context.bm.success,
              text: 'Full sync - 18 changes applied',
              time: '2:14 PM'),
          _HistoryRow(
              icon: Icons.check_rounded,
              color: context.bm.success,
              text: 'Full sync - 3 changes applied',
              time: '10:02 AM'),
          _HistoryRow(
              icon: Icons.warning_amber_rounded,
              color: context.bm.amber,
              text: 'Conflict resolved - 1 item',
              time: 'Yesterday'),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(
      {required this.icon,
      required this.color,
      required this.text,
      required this.time});

  final IconData icon;
  final Color color;
  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: context.bmText.caption)),
          Text(time, style: context.bmText.caption),
        ],
      ),
    );
  }
}

class _ConflictCard extends StatelessWidget {
  const _ConflictCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.danger.withValues(alpha: 0.08),
        border: Border.all(color: context.bm.danger.withValues(alpha: 0.22)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.account_tree_rounded,
                    color: context.bm.dangerText, size: 18),
                SizedBox(width: 8),
                Text('Conflict detected',
                    style: TextStyle(
                        color: context.bm.dangerText,
                        fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
                'Transaction "Big Basket ₹2,340" was edited on 2 devices. Which version do you want to keep?',
                style: context.bmText.caption),
            const SizedBox(height: 12),
            Row(
              children: const <Widget>[
                Expanded(
                    child: BmComingSoonButton(
                        label: 'Keep mine',
                        variant: BmButtonVariant.secondary)),
                SizedBox(width: 8),
                Expanded(
                    child: BmComingSoonButton(
                        label: 'Use server',
                        variant: BmButtonVariant.secondary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
