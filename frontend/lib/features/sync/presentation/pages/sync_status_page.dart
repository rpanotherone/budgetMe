import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/offline/outbox.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:spenticals/features/sync/data/sync_repository.dart';

/// Changes made without a connection: what is waiting, what the server refused, and a way to send them now.
class SyncStatusPage extends ConsumerWidget {
  const SyncStatusPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(syncStateProvider).valueOrNull;
    return BmScreen(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Sync', showBack: true),
          Expanded(
            child: state == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: <Widget>[
                      _Summary(state: state),
                      if (state.waiting.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        _Items(title: 'Waiting to be sent', items: state.waiting),
                      ],
                      if (state.refused.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        _Items(title: 'Not accepted', items: state.refused),
                      ],
                      const SizedBox(height: 12),
                      BmButton(
                        label: 'Try again now',
                        icon: Icons.refresh_rounded,
                        onPressed: () => _retry(context, ref),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Without a connection you can see what you opened before and add, change or delete '
                        'transactions. Everything else needs the internet.',
                        style: context.bmText.caption,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _retry(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(syncRepositoryProvider);
    await repository.retry();
    final state = await repository.status();
    ref.invalidate(syncStateProvider);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(state.waiting.isNotEmpty
              ? 'Could not reach the server. Your changes are kept.'
              : state.refused.isNotEmpty
                  ? 'Some changes were not accepted.'
                  : 'Everything is up to date.')));
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.state});

  final SyncState state;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final waiting = state.waiting.length;
    return MergeSemantics(
      child: BmCard(
        child: Row(
          children: <Widget>[
            Icon(state.online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                color: state.online ? bm.success : bm.amberText, size: 32),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(state.online ? 'Connected' : 'You are offline',
                      style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                      waiting == 0
                          ? 'Nothing is waiting to be sent.'
                          : waiting == 1
                              ? '1 change is waiting to be sent.'
                              : '$waiting changes are waiting to be sent.',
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

class _Items extends ConsumerWidget {
  const _Items({required this.title, required this.items});

  final String title;
  final List<OutboxItem> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bm = context.bm;
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: context.bmText.sectionTitle),
          const SizedBox(height: 6),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(item.label, style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w700)),
                        if (item.error != null)
                          Text(item.error!, style: TextStyle(color: bm.dangerText, fontSize: 12)),
                      ],
                    ),
                  ),
                  if (item.error != null)
                    TextButton(
                      onPressed: () async {
                        await ref.read(syncRepositoryProvider).discard(item.key);
                        ref.invalidate(syncStateProvider);
                      },
                      child: const Text('Discard'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
