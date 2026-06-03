import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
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
          Container(
            padding: EdgeInsets.fromLTRB(
                16, MediaQuery.paddingOf(context).top + 8, 16, 12),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: const Row(
              children: <Widget>[
                Icon(Icons.arrow_back_rounded, color: AppColors.textSecondary),
                SizedBox(width: 12),
                Text('Sync Status', style: AppTextStyles.sectionTitle),
              ],
            ),
          ),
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
                  BmButton(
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

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      color: AppColors.amber.withValues(alpha: 0.15),
      child: const Row(
        children: <Widget>[
          Icon(Icons.wifi_off_rounded, color: Color(0xFFFCD34D)),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('You are offline',
                    style: TextStyle(
                        color: Color(0xFFFCD34D), fontWeight: FontWeight.w900)),
                Text('Changes saved locally. Will sync when online.',
                    style: AppTextStyles.caption),
              ],
            ),
          ),
          Icon(Icons.close_rounded, color: Color(0x99FCD34D)),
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
        color: AppColors.amber.withValues(alpha: 0.1),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Padding(
        padding: EdgeInsets.all(18),
        child: Column(
          children: <Widget>[
            CircleAvatar(
              radius: 26,
              backgroundColor: Color(0x33F59E0B),
              child: Icon(Icons.cloud_off_rounded, color: Color(0xFFFCD34D)),
            ),
            SizedBox(height: 10),
            Text('Offline Mode',
                style: TextStyle(
                    color: Color(0xFFFCD34D),
                    fontSize: 16,
                    fontWeight: FontWeight.w900)),
            SizedBox(height: 4),
            Text('Last synced: Today, 2:14 PM', style: AppTextStyles.caption),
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
        children: const <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                  child: Text('Pending to sync',
                      style: AppTextStyles.sectionTitle)),
              BmPill(label: '4 changes', color: AppColors.amber),
            ],
          ),
          SizedBox(height: 10),
          _SyncRow(
              icon: Icons.add_rounded,
              text: 'Added expense - Pizza Palace Rs 680',
              time: 'Just now'),
          _SyncRow(
              icon: Icons.edit_rounded,
              text: 'Edited allocation - Dining Rs 10,000',
              time: '3 min ago'),
          _SyncRow(
              icon: Icons.add_rounded,
              text: 'Added expense - Auto fuel Rs 2,100',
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
              : const Border(bottom: BorderSide(color: AppColors.border))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: <Widget>[
            const CircleAvatar(radius: 4, backgroundColor: AppColors.amber),
            const SizedBox(width: 10),
            Icon(icon, color: AppColors.textSecondary, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: AppTextStyles.caption)),
            Text(time, style: AppTextStyles.caption),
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
        children: const <Widget>[
          Text('Sync history', style: AppTextStyles.sectionTitle),
          SizedBox(height: 8),
          _HistoryRow(
              icon: Icons.check_rounded,
              color: AppColors.success,
              text: 'Full sync - 18 changes applied',
              time: '2:14 PM'),
          _HistoryRow(
              icon: Icons.check_rounded,
              color: AppColors.success,
              text: 'Full sync - 3 changes applied',
              time: '10:02 AM'),
          _HistoryRow(
              icon: Icons.warning_amber_rounded,
              color: AppColors.amber,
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
          Expanded(child: Text(text, style: AppTextStyles.caption)),
          Text(time, style: AppTextStyles.caption),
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
        color: AppColors.danger.withValues(alpha: 0.08),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.22)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Row(
              children: <Widget>[
                Icon(Icons.account_tree_rounded,
                    color: Color(0xFFFCA5A5), size: 18),
                SizedBox(width: 8),
                Text('Conflict detected',
                    style: TextStyle(
                        color: Color(0xFFFCA5A5), fontWeight: FontWeight.w900)),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
                'Transaction "Big Basket Rs 2,340" was edited on 2 devices. Which version do you want to keep?',
                style: AppTextStyles.caption),
            const SizedBox(height: 12),
            Row(
              children: const <Widget>[
                Expanded(
                    child: BmButton(
                        label: 'Keep mine',
                        variant: BmButtonVariant.secondary)),
                SizedBox(width: 8),
                Expanded(
                    child: BmButton(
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
