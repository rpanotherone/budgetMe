import 'package:spenticals/core/widgets/v2/bm_choice.dart';
import 'package:spenticals/features/sync/data/sync_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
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
                  _WifiOnlyRow(),
                  SizedBox(height: 8),
                  _TryAgainButton(),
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
                Text('Changes are saved on this phone.',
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

/// v2 waiting-changes ring: count of queued changes and the last sync time.
class _OfflineStatusCard extends ConsumerWidget {
  const _OfflineStatusCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(syncStateProvider).valueOrNull;
    if (st == null) return const SizedBox.shrink();
    final bm = context.bm;
    final total = st.queue.isEmpty ? 1 : st.queue.length;
    return MergeSemantics(
      child: BmCard(
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: st.waiting / total,
                      strokeWidth: 7,
                      color: bm.amber,
                      backgroundColor: bm.field,
                    ),
                  ),
                  Text('${st.waiting}',
                      style: TextStyle(
                          color: bm.textPrimary,
                          fontSize: 24,
                          fontWeight: FontWeight.w900)),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('changes waiting to sync',
                      style: TextStyle(
                          color: bm.textPrimary, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('Last synced ${st.lastSynced}',
                      style: TextStyle(color: bm.textSecondary, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
/// v2 queue list from [syncStateProvider].
class _PendingQueueCard extends ConsumerWidget {
  const _PendingQueueCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(syncStateProvider).valueOrNull;
    if (st == null) return const SizedBox.shrink();
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('QUEUE',
              style: TextStyle(
                  color: context.bm.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (var i = 0; i < st.queue.length; i++)
            _SyncRow(item: st.queue[i], last: i == st.queue.length - 1),
        ],
      ),
    );
  }
}
class _SyncRow extends StatelessWidget {
  const _SyncRow({required this.item, this.last = false});

  final SyncItem item;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final tone = item.synced ? bm.success : bm.amber;
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
            border:
                last ? null : Border(bottom: BorderSide(color: bm.border))),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: <Widget>[
              CircleAvatar(radius: 4, backgroundColor: tone),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(item.title,
                        style: TextStyle(
                            color: bm.textPrimary,
                            fontWeight: FontWeight.w700)),
                    Text(item.when,
                        style:
                            TextStyle(color: bm.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
              BmPill(label: item.synced ? 'Synced' : 'Waiting', color: tone),
            ],
          ),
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

/// v2 "Sync only on Wi-Fi" (local preference until settings persistence exists).
class _WifiOnlyRow extends StatefulWidget {
  const _WifiOnlyRow();

  @override
  State<_WifiOnlyRow> createState() => _WifiOnlyRowState();
}

class _WifiOnlyRowState extends State<_WifiOnlyRow> {
  bool _on = true;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text('Sync only on Wi-Fi',
                style: TextStyle(
                    color: context.bm.textPrimary,
                    fontWeight: FontWeight.w700)),
          ),
          BmSwitch(
            value: _on,
            onChanged: (v) => setState(() => _on = v),
            label: 'Sync only on Wi-Fi',
          ),
        ],
      ),
    );
  }
}

class _TryAgainButton extends ConsumerWidget {
  const _TryAgainButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return BmButton(
      label: 'Try again now',
      icon: Icons.refresh_rounded,
      onPressed: () async {
        ref.invalidate(syncStateProvider);
        final messenger = ScaffoldMessenger.of(context);
        // R3-6: the message follows the refreshed state.
        final st = await ref.read(syncStateProvider.future);
        final msg = !st.online
            ? 'Still offline. Changes stay on this phone.'
            : (st.waiting == 0
                ? 'All changes synced.'
                : 'Online. Syncing ${st.waiting} changes.');
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      },
    );
  }
}
