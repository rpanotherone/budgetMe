import 'dart:async';

import 'package:spenticals/core/local/backup/backup_models.dart';
import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_back_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:spenticals/core/widgets/settings/bm_settings_tile.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

/// Security of the open profile. Offline: back up, restore, change the PIN, delete the profile. Online: change the
/// PIN, remove the profile from this phone, delete the account.
class DataSecurityPage extends ConsumerStatefulWidget {
  const DataSecurityPage({super.key});

  @override
  ConsumerState<DataSecurityPage> createState() => _DataSecurityPageState();
}

class _DataSecurityPageState extends ConsumerState<DataSecurityPage> {
  bool _busy = false;
  bool _bioSupported = false;
  bool _bioOn = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadBiometric());
  }

  Future<void> _loadBiometric() async {
    final auth = ref.read(localAuthControllerProvider);
    final id = ref.read(activeOnlineSessionProvider)?.profileId ??
        ref.read(activeLocalSessionProvider)?.identity.userId;
    final supported = await auth.biometricSupported();
    final on = supported && id != null && await auth.biometricEnabledFor(id);
    if (!mounted) return;
    setState(() {
      _bioSupported = supported;
      _bioOn = on;
    });
  }

  Future<void> _toggleBiometric() async {
    final auth = ref.read(localAuthControllerProvider);
    if (_bioOn) {
      await _run(() async {
        await auth.disableBiometric();
        _snack('Biometric unlock turned off.');
      });
    } else {
      final pin = await _askPin(
        title: 'Turn on biometric unlock?',
        message: 'You will unlock with your fingerprint or face instead of typing the PIN. '
            'The PIN keeps working. Enter it to confirm.',
        action: 'Continue',
      );
      if (pin == null) return;
      await _run(() async {
        final ok = await auth.enableBiometric(pin);
        _snack(ok ? 'Biometric unlock is on.' : 'Biometric check was cancelled.');
      });
    }
    await _loadBiometric();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _messageOf(Object e) {
    if (e is BackupException) return e.message;
    if (e is ProfileException) return e.message;
    if (e is PinLockedException) return e.toString();
    return apiErrorMessage(e);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      _snack(_messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backup() => _run(() async {
        // iPad needs an anchor rectangle for the share popover.
        final box = context.findRenderObject() as RenderBox?;
        final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
        final file = await ref.read(localAuthControllerProvider).createBackup();
        await SharePlus.instance.share(ShareParams(
          sharePositionOrigin: origin,
          files: <XFile>[XFile(file.path, mimeType: 'application/octet-stream')],
          fileNameOverrides: <String>[file.fileName],
          subject: 'Spenticals backup',
          text: 'Spenticals backup. Keep this file private: anyone who has it can read your budget data.',
        ));
      });

  Future<void> _restore() async {
    final picked = await openFile();
    final path = picked?.path;
    if (path == null) return;
    final auth = ref.read(localAuthControllerProvider);
    BackupInfo info;
    try {
      info = await auth.inspectBackup(path);
    } catch (e) {
      _snack(_messageOf(e));
      return;
    }
    if (!mounted) return;
    final pin = await _askPin(
      title: 'Replace your data?',
      message:
          'This backup has ${info.transactions} transactions and ${info.plans} budget plans. '
          'It replaces everything in this profile. Your current data is kept once as a safety copy on this '
          'device. Enter your PIN to continue.',
      action: 'Restore',
    );
    if (pin == null) return;
    await _run(() async {
      await auth.restoreBackup(path, pin);
      _snack('Backup restored.');
    });
  }

  Future<void> _changePin() async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _ChangePinDialog(),
    );
    if (result == null) return;
    await _run(() async {
      await ref.read(localAuthControllerProvider).changePin(result.$1, result.$2);
      _snack('PIN changed.');
    });
  }

  Future<void> _delete() async {
    final pin = await _askPin(
      title: 'Delete this profile?',
      message:
          'All budgets, categories and transactions in this profile are deleted from this device. This cannot be '
          'undone. Back up first if you may need the data. Enter your PIN to delete.',
      action: 'Delete',
      danger: true,
    );
    if (pin == null) return;
    await _run(() async {
      await ref.read(localAuthControllerProvider).deleteProfile(pin);
      if (mounted) context.go('/profiles');
    });
  }

  Future<void> _removeFromPhone() async {
    final pin = await _askPin(
      title: 'Remove from this phone?',
      message: 'The profile leaves this phone. Your account and its data stay on the server, and you can sign in '
          'again with your email. Enter your PIN to continue.',
      action: 'Remove',
    );
    if (pin == null) return;
    await _run(() async {
      await ref.read(localAuthControllerProvider).removeOnlineProfile(pin);
      if (mounted) context.go('/profiles');
    });
  }

  Future<void> _deleteAccount() async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (result == null) return;
    await _run(() async {
      await ref.read(localAuthControllerProvider).deleteAccount(result.$1, result.$2);
      if (mounted) context.go('/profiles');
    });
  }

  Future<String?> _askPin({
    required String title,
    required String message,
    required String action,
    bool danger = false,
  }) =>
      showDialog<String>(
        context: context,
        builder: (_) => _PinDialog(
            title: title, message: message, action: action, danger: danger),
      );

  @override
  Widget build(BuildContext context) {
    final text = context.bmText;
    final c = context.bm;
    final online = ref.watch(activeOnlineSessionProvider);
    return BmScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(children: <Widget>[
            BmBackButton(onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/profile');
              }
            }),
            Text(online == null ? 'Backup & security' : 'Account & security', style: text.pageTitle),
          ]),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 8),
                  Text(
                    online == null
                        ? 'Your data lives only on this phone. If you uninstall the app, clear its data or lose the '
                            'phone, it is gone. Back up regularly and keep the file somewhere safe.'
                        : 'Your data is saved to ${online.user.email}. Sign in with that email on any phone to see it.',
                    style: text.body,
                  ),
                  const SizedBox(height: 16),
                  BmCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: <Widget>[
                      if (online == null) BmSettingsTile(
                        icon: Icons.ios_share_rounded,
                        iconColor: c.success,
                        title: 'Back up now',
                        subtitle: 'Save a copy to Files, Drive or send it',
                        onTap: _busy ? null : () => unawaited(_backup()),
                      ),
                      if (online == null) BmSettingsTile(
                        icon: Icons.settings_backup_restore_rounded,
                        iconColor: c.chartBlue,
                        title: 'Restore from a backup',
                        subtitle: 'Replace this profile with a saved copy',
                        onTap: _busy ? null : () => unawaited(_restore()),
                      ),
                      if (_bioSupported)
                        BmSettingsTile(
                          icon: Icons.fingerprint_rounded,
                          iconColor: c.accent,
                          title: 'Unlock with biometrics',
                          subtitle: 'Fingerprint or face. Your PIN always works too',
                          trailing: Switch(
                            value: _bioOn,
                            onChanged:
                                _busy ? null : (_) => unawaited(_toggleBiometric()),
                          ),
                          onTap: _busy ? null : () => unawaited(_toggleBiometric()),
                        ),
                      BmSettingsTile(
                        icon: Icons.pin_outlined,
                        iconColor: c.accent,
                        title: 'Change PIN',
                        subtitle: 'The PIN cannot be recovered if forgotten',
                        onTap: _busy ? null : () => unawaited(_changePin()),
                      ),
                      if (online == null)
                        BmSettingsTile(
                          icon: Icons.delete_outline_rounded,
                          iconColor: c.dangerText,
                          title: 'Delete this profile',
                          subtitle: 'Removes all its data from this device',
                          showDivider: false,
                          onTap: _busy ? null : () => unawaited(_delete()),
                        )
                      else ...<Widget>[
                        BmSettingsTile(
                          icon: Icons.phonelink_erase_rounded,
                          iconColor: c.chartBlue,
                          title: 'Remove from this phone',
                          subtitle: 'Your account is not deleted',
                          onTap: _busy ? null : () => unawaited(_removeFromPhone()),
                        ),
                        BmSettingsTile(
                          icon: Icons.delete_forever_outlined,
                          iconColor: c.dangerText,
                          title: 'Delete account',
                          subtitle: 'Permanently deletes your data on the server',
                          showDivider: false,
                          onTap: _busy ? null : () => unawaited(_deleteAccount()),
                        ),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 16),
                  if (online == null) Text(
                    'Backup files are not encrypted. Anyone who gets the file can read your budget, so do not '
                    'post it publicly.',
                    style: text.caption,
                  ),
                  if (_busy) ...<Widget>[
                    const SizedBox(height: 16),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PinDialog extends StatefulWidget {
  const _PinDialog({
    required this.title,
    required this.message,
    required this.action,
    required this.danger,
  });

  final String title;
  final String message;
  final String action;
  final bool danger;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final TextEditingController _pin = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(widget.message),
            const SizedBox(height: 12),
            BmTextField(
              label: 'PIN',
              hint: '••••',
              obscureText: true,
              controller: _pin,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => Navigator.of(context).pop(_pin.text),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_pin.text),
          style: widget.danger
              ? TextButton.styleFrom(foregroundColor: context.bm.dangerText)
              : null,
          child: Text(widget.action),
        ),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final TextEditingController _pin = TextEditingController();
  final TextEditingController _password = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() => Navigator.of(context).pop((_pin.text, _password.text));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Your account, budgets and entries are deleted from the server. Entries you added to a shared '
                'group stay there, without your name. This cannot be undone.'),
            const SizedBox(height: 12),
            BmTextField(
              label: 'PIN',
              hint: '••••',
              obscureText: true,
              controller: _pin,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            BmTextField(
              label: 'Account password',
              hint: '••••••••',
              obscureText: true,
              controller: _password,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        TextButton(
          onPressed: _submit,
          style: TextButton.styleFrom(foregroundColor: context.bm.dangerText),
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}

class _ChangePinDialog extends StatefulWidget {
  const _ChangePinDialog();

  @override
  State<_ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends State<_ChangePinDialog> {
  final TextEditingController _old = TextEditingController();
  final TextEditingController _new = TextEditingController();
  final TextEditingController _again = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _again.dispose();
    super.dispose();
  }

  void _submit() {
    if (_new.text != _again.text) {
      setState(() => _error = 'The new PINs do not match');
      return;
    }
    Navigator.of(context).pop((_old.text, _new.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change PIN'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            BmTextField(
              label: 'Current PIN',
              hint: '••••',
              obscureText: true,
              controller: _old,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            BmTextField(
              label: 'New PIN (4 to 64 characters)',
              hint: '••••',
              obscureText: true,
              controller: _new,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            BmTextField(
              label: 'Repeat the new PIN',
              hint: '••••',
              obscureText: true,
              controller: _again,
              keyboardType: TextInputType.visiblePassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(_error!,
                  style: TextStyle(color: context.bm.dangerText, fontSize: 13)),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel')),
        TextButton(onPressed: _submit, child: const Text('Change')),
      ],
    );
  }
}
