import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/push/push_service.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_choice.dart';
import 'package:spenticals/features/notifications/data/notification_settings_repository.dart';

/// Which alerts an online account also gets on the phone's notification bar and by e-mail.
class NotificationSettingsPage extends ConsumerStatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  ConsumerState<NotificationSettingsPage> createState() => _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends ConsumerState<NotificationSettingsPage> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(notificationSettingsProvider);
    final pushHere = ref.watch(pushServiceProvider).available;
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Notification settings', showBack: true),
          Expanded(
            child: AsyncValueView<NotificationSettings>(
              value: settings,
              onRetry: () => ref.invalidate(notificationSettingsProvider),
              data: (s) => ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  _Channel(
                    title: 'Push notifications',
                    note: !s.pushAvailable
                        ? 'The server is not set up to send these yet.'
                        : !pushHere
                            ? 'This version of the app cannot receive them.'
                            : 'On this phone, even when the app is closed.',
                    value: s.pushEnabled && s.pushAvailable && pushHere,
                    onChanged: s.pushAvailable && pushHere && !_saving ? (v) => _save(s, push: v) : null,
                  ),
                  const SizedBox(height: 12),
                  _Channel(
                    title: 'E-mail',
                    note: s.emailAvailable
                        ? 'New alerts, sent to your account address.'
                        : 'The server cannot send e-mail to this account yet.',
                    value: s.emailEnabled && s.emailAvailable,
                    onChanged: s.emailAvailable && !_saving ? (v) => _save(s, email: v) : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'You are told about budgets near or over their limit, large expenses, recurring entries, and '
                    'shared expenses and payments added by others. Messages can show amounts on your lock screen.',
                    style: context.bmText.caption,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _save(NotificationSettings current, {bool? push, bool? email}) async {
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(notificationSettingsRepositoryProvider);
    final service = ref.read(pushServiceProvider);
    setState(() => _saving = true);
    try {
      if (push == true) {
        final token = await service.token(ask: true);
        if (token == null) {
          messenger.showSnackBar(
              const SnackBar(content: Text('Allow notifications for Spenticals in the phone settings first.')));
          return;
        }
        await repository.registerDevice(token, service.platform);
      }
      await repository.save(push: push ?? current.pushEnabled, email: email ?? current.emailEnabled);
      ref.invalidate(notificationSettingsProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _Channel extends StatelessWidget {
  const _Channel({required this.title, required this.note, required this.value, required this.onChanged});

  final String title;
  final String note;
  final bool value;

  /// Null: the channel cannot be switched.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: TextStyle(color: context.bm.textPrimary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(note, style: context.bmText.caption),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (onChanged != null) BmSwitch(value: value, onChanged: onChanged!, label: title),
        ],
      ),
    );
  }
}
