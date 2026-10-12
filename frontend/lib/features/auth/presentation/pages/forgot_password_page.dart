import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/features/auth/presentation/pages/register_page.dart'
    show registerLoginExtra;
import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/inputs/bm_text_field.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:budgetme/core/widgets/progress/bm_step_indicator.dart';
import 'package:budgetme/features/auth/data/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _resetTokenController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _loading = false;
  bool _resetRequested = false;
  bool _passwordVisible = false;
  String? _devResetToken;

  @override
  void dispose() {
    _destinationController.dispose();
    _resetTokenController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _requestReset() async {
    await _guard(() async {
      final token = await ref
          .read(authRepositoryProvider)
          .forgotPassword(_destinationController.text);
      setState(() {
        _resetRequested = true;
        _devResetToken = token;
        if (token != null) {
          _resetTokenController.text = token;
        }
      });
    });
  }

  Future<void> _resetPassword() async {
    await _guard(() async {
      await ref.read(authRepositoryProvider).resetPassword(
            resetToken: _resetTokenController.text,
            newPassword: _passwordController.text,
          );
      if (mounted) {
        context.go('/register', extra: registerLoginExtra);
      }
    });
  }

  Future<void> _guard(Future<void> Function() action) async {
    setState(() {
      _loading = true;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(apiErrorMessage(error))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BmScreen(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            IconButton.filledTonal(
              onPressed: () =>
                  context.go('/register', extra: registerLoginExtra),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const SizedBox(height: 22),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.18),
                border:
                    Border.all(color: AppColors.amber.withValues(alpha: 0.35)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const SizedBox(
                width: 52,
                height: 52,
                child: Icon(
                  Icons.lock_open_rounded,
                  color: Color(0xFFFCD34D),
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Forgot password?', style: AppTextStyles.pageTitle),
            const SizedBox(height: 6),
            const Text(
              'Request a reset token, then set a new password for your account.',
              style: AppTextStyles.body,
            ),
            const SizedBox(height: 26),
            BmStepIndicator(
              currentStep: _resetRequested ? 1 : 0,
              labels: const <String>['Identify', 'Token', 'New password'],
            ),
            const SizedBox(height: 24),
            BmTextField(
              controller: _destinationController,
              label: 'Email or phone',
              hint: 'you@example.com',
              icon: Icons.mail_rounded,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 18),
            BmButton(
              label: _loading ? 'Sending...' : 'Send Reset Token',
              onPressed: _loading ? null : _requestReset,
            ),
            if (_resetRequested) ...<Widget>[
              const SizedBox(height: 18),
              BmCard(
                child: Text(
                  _devResetToken == null
                      ? 'If the account exists, a reset code was sent. Enter it below.'
                      : 'Development reset token: $_devResetToken',
                  style: const TextStyle(
                    color: Color(0xFF6EE7B7),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              BmTextField(
                controller: _resetTokenController,
                label: 'Reset token',
                hint: 'Enter the reset code you received',
                icon: Icons.key_rounded,
              ),
              const SizedBox(height: 14),
              BmTextField(
                controller: _passwordController,
                label: 'New password',
                hint: '••••••••',
                icon: Icons.lock_rounded,
                obscureText: !_passwordVisible,
                trailing: IconButton(
                  tooltip: _passwordVisible ? 'Hide password' : 'Show password',
                  onPressed: () {
                    setState(() {
                      _passwordVisible = !_passwordVisible;
                    });
                  },
                  icon: Icon(
                    _passwordVisible
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    color: AppColors.textTertiary,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              BmButton(
                label: _loading ? 'Saving...' : 'Reset Password',
                onPressed: _loading ? null : _resetPassword,
              ),
            ],
            const SizedBox(height: 8),
            BmButton(
              label: 'Back to Login',
              variant: BmButtonVariant.ghost,
              onPressed: () =>
                  context.go('/register', extra: registerLoginExtra),
            ),
          ],
        ),
      ),
    );
  }
}
