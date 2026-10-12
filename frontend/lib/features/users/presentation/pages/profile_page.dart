import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/core/widgets/settings/bm_settings_tile.dart';
import 'package:budgetme/features/auth/application/auth_session_controller.dart';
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
      loading: () => const Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (Object error, StackTrace stackTrace) => Scaffold(
        backgroundColor: AppColors.surface,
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
          return Scaffold(
            backgroundColor: AppColors.surface,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: BmButton(
                  label: 'Log In',
                  onPressed: () => context.go('/register'),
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
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 16,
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
                        ),
                        const BmSettingsTile(
                          icon: Icons.notifications_rounded,
                          iconColor: AppColors.success,
                          title: 'Notifications',
                          subtitle: 'Email, SMS, WhatsApp, Push',
                        ),
                        BmSettingsTile(
                          icon: Icons.language_rounded,
                          iconColor: AppColors.amber,
                          title: 'Language',
                          subtitle: user.locale ?? 'en-IN',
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
                      children: const <Widget>[
                        BmSettingsTile(
                          icon: Icons.lock_rounded,
                          iconColor: Color(0xFFFCA5A5),
                          title: 'Change Password',
                        ),
                        BmSettingsTile(
                          icon: Icons.fingerprint_rounded,
                          iconColor: Color(0xFF6EE7B7),
                          title: 'Biometric Login',
                          subtitle: 'Fingerprint / Face ID',
                          showDivider: false,
                          trailing: _SwitchMock(),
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
          const BmBottomNav(activeIndex: 4),
        ],
      ),
    );
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    WidgetRef ref,
    UserProfile user,
  ) async {
    final TextEditingController nameController = TextEditingController(
      text: user.fullName ?? '',
    );
    final TextEditingController phoneController = TextEditingController(
      text: user.phone ?? '',
    );
    final TextEditingController currencyController = TextEditingController(
      text: user.preferredCurrency ?? 'INR',
    );
    final TextEditingController localeController = TextEditingController(
      text: user.locale ?? 'en-IN',
    );

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceHigh,
          title: const Text(
            'Edit profile',
            style: TextStyle(color: AppColors.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: nameController,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneController,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: currencyController,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Currency'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: localeController,
                  style: const TextStyle(color: AppColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Locale'),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  await ref
                      .read(authSessionControllerProvider.notifier)
                      .updateProfile(
                        fullName: nameController.text,
                        phone: phoneController.text,
                        preferredCurrency: currencyController.text,
                        locale: localeController.text,
                      );
                } catch (error) {
                  messenger.showSnackBar(
                    SnackBar(content: Text(apiErrorMessage(error))),
                  );
                }
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    nameController.dispose();
    phoneController.dispose();
    currencyController.dispose();
    localeController.dispose();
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

class _SwitchMock extends StatelessWidget {
  const _SwitchMock();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.success,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: const SizedBox(
        width: 36,
        height: 20,
        child: Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: EdgeInsets.only(right: 3),
            child: CircleAvatar(
              radius: 7,
              backgroundColor: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
