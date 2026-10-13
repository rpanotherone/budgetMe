import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/features/auth/presentation/pages/register_page.dart'
    show loginPath;
import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/core/widgets/settings/bm_settings_tile.dart';
import 'package:budgetme/features/auth/application/auth_session_controller.dart';
import 'package:budgetme/features/users/application/local_settings.dart';
import 'package:budgetme/features/users/data/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionControllerProvider);

    return session.when(
      loading: () => const BmPage(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (Object error, StackTrace stackTrace) => BmPage(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              error.toString(),
              style: AppTextStyles.body,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      data: (UserProfile? user) {
        if (user == null) {
          return BmPage(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: BmButton(
                  label: 'Log In',
                  onPressed: () => context.go(loginPath),
                ),
              ),
            ),
          );
        }

        return _ProfileContent(user: user);
      },
    );
  }
}

class _ProfileContent extends ConsumerWidget {
  const _ProfileContent({required this.user});

  final UserProfile user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return BmPage(
      bottomNavigationBar: const BmBottomNav(),
      body: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + bmHeaderTopGap,
              20,
              24,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Color(0xFF2A0F6E),
                  AppColors.surface,
                ],
              ),
            ),
            child: Column(
              children: <Widget>[
                Align(
                  alignment: Alignment.centerRight,
                  child: BmButton(
                    label: 'Edit',
                    icon: Icons.edit_rounded,
                    variant: BmButtonVariant.secondary,
                    fullWidth: false,
                    onPressed: () => _showEditProfileDialog(
                      context,
                      ref,
                      user,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 72,
                  height: 72,
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: <Color>[AppColors.brand, AppColors.amber],
                    ),
                  ),
                  child: CircleAvatar(
                    backgroundColor: AppColors.surface,
                    child: Text(
                      user.initials,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user.fullName ?? user.email,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${user.email}${user.phone == null ? '' : '  |  ${user.phone}'}',
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    const BmPill(
                      label: 'Free',
                      color: AppColors.lavender,
                      icon: Icons.workspace_premium_rounded,
                    ),
                    BmPill(
                      label: user.emailVerified ? 'Verified' : 'Unverified',
                      color: user.emailVerified
                          ? AppColors.success
                          : AppColors.amber,
                      icon: user.emailVerified
                          ? Icons.check_rounded
                          : Icons.info_rounded,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const _ProfileStats(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const _SectionLabel('Preferences'),
                  BmCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: <Widget>[
                        BmSettingsTile(
                          icon: Icons.currency_rupee_rounded,
                          iconColor: AppColors.lavender,
                          title: 'Currency',
                          subtitle: user.preferredCurrency ?? 'INR',
                          onTap: comingSoon(context, 'Currency settings'),
                        ),
                        BmSettingsTile(
                          icon: Icons.notifications_rounded,
                          iconColor: AppColors.success,
                          title: 'Notification preferences',
                          subtitle: 'Email, SMS, WhatsApp, Push',
                          onTap:
                              comingSoon(context, 'Notification preferences'),
                        ),
                        BmSettingsTile(
                          icon: Icons.language_rounded,
                          iconColor: AppColors.amber,
                          title: 'Language',
                          subtitle: user.locale ?? 'en-IN',
                          onTap: comingSoon(context, 'Language settings'),
                          showDivider: false,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionLabel('Security'),
                  BmCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: <Widget>[
                        BmSettingsTile(
                          icon: Icons.lock_rounded,
                          iconColor: const Color(0xFFFCA5A5),
                          title: 'Change Password',
                          onTap: comingSoon(context, 'Change password'),
                        ),
                        const BmSettingsTile(
                          icon: Icons.fingerprint_rounded,
                          iconColor: Color(0xFF6EE7B7),
                          title: 'Biometric Login',
                          subtitle: 'Fingerprint / Face ID',
                          showDivider: false,
                          trailing: _BiometricSwitch(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionLabel('More'),
                  BmCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: <Widget>[
                        BmSettingsTile(
                          icon: Icons.notifications_active_rounded,
                          iconColor: AppColors.success,
                          title: 'Notifications',
                          onTap: () => context.push('/notifications'),
                        ),
                        BmSettingsTile(
                          icon: Icons.sync_rounded,
                          iconColor: AppColors.lavender,
                          title: 'Sync status',
                          onTap: () => context.push('/sync-status'),
                        ),
                        BmSettingsTile(
                          icon: Icons.download_rounded,
                          iconColor: AppColors.amber,
                          title: 'Export data',
                          onTap: () => context.push('/export'),
                        ),
                        BmSettingsTile(
                          icon: Icons.palette_rounded,
                          iconColor: const Color(0xFF93C5FD),
                          title: 'Icon manager',
                          onTap: () => context.push('/icon-manager'),
                          showDivider: false,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  BmButton(
                    label: 'Sign Out',
                    icon: Icons.logout_rounded,
                    variant: BmButtonVariant.danger,
                    onPressed: () async {
                      await ref
                          .read(authSessionControllerProvider.notifier)
                          .logout();
                      if (context.mounted) {
                        context.go('/register');
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    WidgetRef ref,
    UserProfile user,
  ) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => _EditProfileDialog(user: user),
    );
  }
}

/// Owns (and disposes) its text controllers, so they live exactly as long as the dialog's widgets, including the
/// closing animation.
class _EditProfileDialog extends ConsumerStatefulWidget {
  const _EditProfileDialog({required this.user});

  final UserProfile user;

  @override
  ConsumerState<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends ConsumerState<_EditProfileDialog> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.user.fullName ?? '');
  late final TextEditingController _phone =
      TextEditingController(text: widget.user.phone ?? '');
  late final TextEditingController _currency =
      TextEditingController(text: widget.user.preferredCurrency ?? 'INR');
  late final TextEditingController _locale =
      TextEditingController(text: widget.user.locale ?? 'en-IN');
  String? _serverError;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _currency.dispose();
    _locale.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _saving = true;
      _serverError = null;
    });
    final navigator = Navigator.of(context);
    try {
      await ref.read(authSessionControllerProvider.notifier).updateProfile(
            fullName: _name.text.trim(),
            phone: _phone.text.trim(),
            preferredCurrency: _currency.text.trim(),
            locale: _locale.text.trim(),
          );
    } catch (error) {
      // Keep the dialog open with everything the user typed and show the (friendly) reason inline.
      if (mounted) {
        setState(() {
          _saving = false;
          _serverError = apiErrorMessage(error);
        });
      }
      return;
    }
    if (mounted) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    const textStyle = TextStyle(color: AppColors.textPrimary);
    return AlertDialog(
      backgroundColor: AppColors.surfaceHigh,
      title: const Text(
        'Edit profile',
        style: TextStyle(color: AppColors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextFormField(
                controller: _name,
                style: textStyle,
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return 'Full name is required';
                  if (t.length > 100) {
                    return 'Full name must be at most 100 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phone,
                style: textStyle,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
                validator: (v) => (v ?? '').trim().length > 20
                    ? 'Phone must be at most 20 characters'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _currency,
                style: textStyle,
                decoration: const InputDecoration(labelText: 'Currency'),
                validator: (v) => (v ?? '').trim().length == 3
                    ? null
                    : 'Use a 3-letter currency code (e.g. INR)',
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _locale,
                style: textStyle,
                decoration: const InputDecoration(labelText: 'Locale'),
                validator: (v) => (v ?? '').trim().length > 10
                    ? 'Locale must be at most 10 characters'
                    : null,
              ),
              if (_serverError != null) ...<Widget>[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _serverError!,
                    style: const TextStyle(color: AppColors.danger),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class _ProfileStats extends StatelessWidget {
  const _ProfileStats();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: const <Widget>[
          _ProfileStat(value: '0', label: 'Plans'),
          _ProfileStat(value: '0', label: 'Groups'),
          _ProfileStat(value: '0', label: 'Transactions', last: true),
        ],
      ),
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({
    required this.value,
    required this.label,
    this.last = false,
  });

  final String value;
  final String label;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(right: BorderSide(color: AppColors.border)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: <Widget>[
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(label, style: AppTextStyles.caption),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 8),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: AppColors.textTertiary,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Real, persisted-on-device toggle. NOTE: only the preference is stored; the biometric prompt itself is not
/// wired yet (see UI_PLACEHOLDERS.md).
class _BiometricSwitch extends ConsumerWidget {
  const _BiometricSwitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(localToggleProvider('biometric_login'));
    return MergeSemantics(
      child: Semantics(
        label: 'Biometric login',
        child: Switch(
          value: on,
          activeThumbColor: AppColors.success,
          onChanged: (v) =>
              ref.read(localToggleProvider('biometric_login').notifier).set(v),
        ),
      ),
    );
  }
}
