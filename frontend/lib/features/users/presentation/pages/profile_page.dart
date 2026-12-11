import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/widgets/feedback/bm_alert.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:dio/dio.dart';
import 'package:spenticals/features/auth/presentation/pages/register_page.dart'
    show loginPath;
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/validation/validators.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/core/widgets/settings/bm_settings_tile.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/core/theme/theme_mode_controller.dart';
import 'package:spenticals/features/users/application/local_settings.dart';
import 'package:spenticals/features/users/presentation/widgets/appearance_sheet.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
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
              style: context.bmText.body,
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'You are signed out.',
                      style: context.bmText.pageTitle.copyWith(
                          fontWeight: FontWeight.w400,
                          color: context.bm.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    BmButton(
                      label: 'Log In',
                      onPressed: () => context.go(loginPath),
                    ),
                  ],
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
              MediaQuery.paddingOf(context).top + 4,
              20,
              24,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  context.bm.backgroundGradientStart,
                  context.bm.surface,
                ],
              ),
            ),
            // v2 (design/v2/Profile): avatar tile | name, email, Verified | Edit, in one row.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                IconButton(
                  tooltip: 'Back',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/home'),
                  icon: Icon(Icons.arrow_back_rounded,
                      color: context.bm.textSecondary),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: context.bm.brand,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        user.initials,
                        style: TextStyle(
                          color: context.bm.onBrand,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            user.fullName ?? user.email,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.bm.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${user.email}${user.phone == null ? '' : '  |  ${formatPhoneDisplay(user.phone)}'}',
                            style: TextStyle(
                                color: context.bm.textSecondary, fontSize: 12),
                          ),
                          const SizedBox(height: 6),
                          BmPill(
                            label:
                                user.emailVerified ? 'Verified' : 'Unverified',
                            color: user.emailVerified
                                ? context.bm.success
                                : context.bm.amber,
                            icon: user.emailVerified
                                ? Icons.check_rounded
                                : Icons.info_rounded,
                          ),
                        ],
                      ),
                    ),
                    BmButton(
                      label: 'Edit',
                      icon: Icons.edit_rounded,
                      variant: BmButtonVariant.secondary,
                      fullWidth: false,
                      onPressed: () =>
                          _showEditProfileDialog(context, ref, user),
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
                  const _SectionLabel('Money'),
                  BmCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: <Widget>[
                        BmSettingsTile(
                          icon: Icons.category_rounded,
                          iconColor: context.bm.amber,
                          title: 'Categories',
                          subtitle: 'Envelopes and icons',
                          onTap: () => context.push('/categories'),
                        ),
                        BmSettingsTile(
                          icon: Icons.account_balance_rounded,
                          iconColor: context.bm.chartBlue,
                          title: 'Loans & EMIs',
                          subtitle: 'Borrowed and lent',
                          onTap: () => context.push('/loans'),
                        ),
                        BmSettingsTile(
                          icon: Icons.trending_up_rounded,
                          iconColor: context.bm.success,
                          title: 'Investments',
                          subtitle: 'What you hold',
                          onTap: () => context.push('/investments'),
                        ),
                        // Shared groups live on the server: an offline profile does not have them.
                        if (ref.watch(dataSourceProvider) == DataSource.remote)
                          BmSettingsTile(
                            icon: Icons.groups_rounded,
                            iconColor: context.bm.accent,
                            title: showUnfinishedControls
                                ? 'Groups & splits'
                                : 'Groups',
                            subtitle: 'Shared expenses',
                            onTap: () => context.push('/groups'),
                            showDivider: true,
                          ),
                        BmSettingsTile(
                          icon: Icons.event_repeat_rounded,
                          iconColor: context.bm.amber,
                          title: 'Recurring',
                          subtitle: 'Rent, salary, subscriptions',
                          onTap: () => context.push('/recurring'),
                          showDivider: false,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionLabel('Tools'),
                  BmCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: <Widget>[
                        if (showUnfinishedControls)
                          BmSettingsTile(
                            icon: Icons.auto_awesome_rounded,
                            iconColor: context.bm.accent,
                            title: 'Insights',
                            subtitle: 'What your money did this month',
                            onTap: () => context.push('/insights'),
                          ),
                        BmSettingsTile(
                          icon: Icons.bar_chart_rounded,
                          iconColor: context.bm.chartBlue,
                          title: 'Reports',
                          subtitle: 'Spending by month and category',
                          onTap: () => context.push('/reports'),
                        ),
                        BmSettingsTile(
                          icon: Icons.dashboard_customize_rounded,
                          iconColor: context.bm.accent,
                          title: 'Home layout',
                          subtitle: 'Move or hide parts of Home',
                          onTap: () => context.push('/home-layout'),
                        ),
                        BmSettingsTile(
                          icon: Icons.rule_rounded,
                          iconColor: context.bm.success,
                          title: 'Rules',
                          subtitle: 'Pick categories, flag large spends',
                          onTap: () => context.push('/rules'),
                        ),
                        BmSettingsTile(
                          icon: Icons.download_rounded,
                          iconColor: context.bm.amber,
                          title: 'Export data',
                          subtitle: 'A CSV file',
                          onTap: () => context.push('/export'),
                          showDivider: false,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _SectionLabel('App'),
                  BmCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: <Widget>[
                        BmSettingsTile(
                          icon: Icons.brightness_6_rounded,
                          iconColor: context.bm.accent,
                          title: 'Appearance',
                          subtitle:
                              themeModeLabel(ref.watch(themeModeProvider)),
                          semanticHint: 'Opens appearance options',
                          onTap: () => showAppearanceSheet(context),
                        ),
                        BmSettingsTile(
                          icon: Icons.privacy_tip_outlined,
                          iconColor: context.bm.accent,
                          title: 'Privacy policy',
                          subtitle: 'What stays on your device',
                          onTap: () => context.push('/privacy'),
                        ),
                        if (showUnfinishedControls)
                          BmSettingsTile(
                            icon: Icons.notifications_rounded,
                            iconColor: context.bm.success,
                            title: 'Notifications',
                            subtitle: 'Email, SMS, WhatsApp, Push',
                            onTap: () => context.push('/notifications'),
                          ),
                        // What only an online profile has: alerts sent by the server, and a queue for offline changes.
                        if (ref.watch(activeOnlineSessionProvider) !=
                            null) ...<Widget>[
                          BmSettingsTile(
                            icon: Icons.notifications_active_outlined,
                            iconColor: context.bm.success,
                            title: 'Notification settings',
                            subtitle: 'Push and e-mail alerts',
                            onTap: () => context.push('/notification-settings'),
                          ),
                          BmSettingsTile(
                            icon: Icons.sync_rounded,
                            iconColor: context.bm.accent,
                            title: 'Sync',
                            subtitle: 'Changes made offline',
                            onTap: () => context.push('/sync-status'),
                          ),
                        ],
                        if (ref.watch(dataSourceProvider) ==
                            DataSource.local) ...<Widget>[
                          BmSettingsTile(
                            icon: Icons.cloud_upload_outlined,
                            iconColor: context.bm.success,
                            title: 'Go online',
                            subtitle: 'Move this profile to an account',
                            onTap: () => context.push('/go-online'),
                          ),
                          BmSettingsTile(
                            icon: Icons.shield_outlined,
                            iconColor: context.bm.accent,
                            title: 'Backup & security',
                            subtitle: 'Back up, restore, change PIN',
                            onTap: () => context.push('/data-security'),
                          ),
                        ] else if (ref.watch(profileAppProvider))
                          BmSettingsTile(
                            icon: Icons.shield_outlined,
                            iconColor: context.bm.accent,
                            title: 'Account & security',
                            subtitle: 'Change PIN, delete account',
                            onTap: () => context.push('/data-security'),
                          )
                        else if (showUnfinishedControls)
                          BmSettingsTile(
                            icon: Icons.sync_rounded,
                            iconColor: context.bm.accent,
                            title: 'Sync & backup',
                            subtitle: 'All changes synced',
                            onTap: () => context.push('/sync-status'),
                          ),
                        BmSettingsTile(
                          icon: Icons.currency_rupee_rounded,
                          iconColor: context.bm.accent,
                          title: 'Currency',
                          subtitle: user.preferredCurrency ?? 'INR',
                          onTap: showUnfinishedControls
                              ? comingSoon(context, 'Currency settings')
                              : null,
                        ),
                        BmSettingsTile(
                          icon: Icons.language_rounded,
                          iconColor: context.bm.amber,
                          title: 'Language',
                          subtitle: user.locale ?? 'en-IN',
                          onTap: showUnfinishedControls
                              ? comingSoon(context, 'Language settings')
                              : null,
                        ),
                      ],
                    ),
                  ),
                  if (showUnfinishedControls) ...<Widget>[
                    const SizedBox(height: 18),
                    const _SectionLabel('Security'),
                    BmCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: <Widget>[
                          BmSettingsTile(
                            icon: Icons.lock_rounded,
                            iconColor: context.bm.dangerText,
                            title: 'Change Password',
                            onTap: comingSoon(context, 'Change password'),
                          ),
                          BmSettingsTile(
                            icon: Icons.verified_user_outlined,
                            iconColor: context.bm.glyph(BmTone.success),
                            title: 'Biometric Login',
                            subtitle: 'Fingerprint / Face ID',
                            showDivider: false,
                            trailing: _BiometricSwitch(),
                          ),
                        ],
                      ),
                    ),
                  ],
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
                        context.go(ref.read(profileAppProvider)
                            ? '/profiles'
                            : '/register');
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
      TextEditingController(text: formatPhoneDisplay(widget.user.phone));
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
            phone:
                _phone.text.trim().isEmpty ? '' : normalizePhone(_phone.text),
            preferredCurrency: _currency.text.trim(),
            locale: _locale.text.trim(),
          );
    } catch (error) {
      // Keep the dialog open with everything the user typed and show the (friendly) reason inline.
      if (mounted) {
        final offline = error is DioException && error.response == null;
        setState(() {
          _saving = false;
          // A rejected value is shown inline; a connection failure is a snack bar and the dialog stays open.
          _serverError = offline ? null : apiErrorMessage(error);
        });
        if (offline) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                "Couldn't update your profile. Check your connection and try again."),
          ));
        }
      }
      return;
    }
    if (mounted) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(color: context.bm.textPrimary);
    return PopScope(
      canPop: !_saving, // not dismissible while saving
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        label: 'Edit profile',
        explicitChildNodes: true,
        child: _dialog(context, textStyle),
      ),
    );
  }

  // error message with an icon (UX-THEME-12: colour is never the only cue)
  Widget _errorRow(BuildContext context, String message) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.error_rounded,
                size: 14, color: context.bm.dangerText),
          ),
          const SizedBox(width: 6),
          Flexible(child: Text(message)),
        ],
      );

  Widget _dialog(BuildContext context, TextStyle textStyle) {
    final c = context.bm;
    OutlineInputBorder border(Color color, double w) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide:
              w == 0 ? BorderSide.none : BorderSide(color: color, width: w),
        );
    // UX-THEME-12: filled fields, inset label, 2 px focus ring (no notched outline).
    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          errorMaxLines: 3,
          errorStyle: TextStyle(
            color: c.dangerText,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          filled: true,
          fillColor: c.field,
          border: border(c.field, 0),
          enabledBorder: border(c.field, 0),
          focusedBorder: border(c.focusRing, 2),
          errorBorder: border(c.danger, 1),
          focusedErrorBorder: border(c.danger, 2),
        );
    return AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl)),
      backgroundColor: context.bm.surfaceHigh,
      title: Text(
        'Edit profile',
        style: TextStyle(color: context.bm.textPrimary),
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
                decoration: deco('Full name'),
                errorBuilder: _errorRow,
                validator: validateFullName,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phone,
                style: textStyle,
                keyboardType: TextInputType.phone,
                decoration: deco('Phone'),
                errorBuilder: _errorRow,
                validator: validatePhoneOptional,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _currency,
                style: textStyle,
                decoration: deco('Currency'),
                errorBuilder: _errorRow,
                validator: (v) => (v ?? '').trim().length == 3
                    ? null
                    : 'Use a 3-letter currency code (e.g. INR)',
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _locale,
                style: textStyle,
                decoration: deco('Locale'),
                errorBuilder: _errorRow,
                validator: (v) => (v ?? '').trim().length > 10
                    ? 'Locale must be at most 10 characters'
                    : null,
              ),
              if (_serverError != null) ...<Widget>[
                const SizedBox(height: 12),
                BmAlert(
                  message: _serverError!,
                  child: Text(
                    _serverError!,
                    style: TextStyle(color: context.bm.dangerText),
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
          child: _saving
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    const Text('Saving...'),
                  ],
                )
              : const Text('Save'),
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
      decoration: BoxDecoration(
        color: context.bm.card,
        border: Border(bottom: BorderSide(color: context.bm.border)),
      ),
      child: Row(
        children: const <Widget>[
          // v2 stats strip (design/v2/Profile). Values stay 0 until the stats endpoint exists.
          _ProfileStat(value: '0', label: 'Entries'),
          _ProfileStat(value: '0', label: 'Months on plan'),
          _ProfileStat(value: '₹0', label: 'Saved', last: true),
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
          border:
              last ? null : Border(right: BorderSide(color: context.bm.border)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: <Widget>[
              Text(
                value,
                style: TextStyle(
                  color: context.bm.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(label,
                  style: context.bmText.caption
                      .copyWith(color: context.bm.textSecondary)),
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
        style: TextStyle(
          color: context.bm.textSecondary,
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
          onChanged: (v) =>
              ref.read(localToggleProvider('biometric_login').notifier).set(v),
        ),
      ),
    );
  }
}
