import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/features/auth/presentation/pages/register_page.dart'
    show loginPath;
import 'package:budgetme/core/validation/validators.dart';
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
  bool _resetDone = false;
  String? _passwordError;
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
    if (_loading || _resetTokenController.text.trim().isEmpty) {
      return;
    }
    final passwordError = validateNewPassword(_passwordController.text);
    if (passwordError != null) {
      setState(() => _passwordError = passwordError);
      return;
    }
    await _guard(() async {
      await ref.read(authRepositoryProvider).resetPassword(
            resetToken: _resetTokenController.text.trim(),
            newPassword: _passwordController.text,
          );
      if (mounted) {
        // success state (UX-THEME-6): password updated; other sessions were revoked by the server
        setState(() => _resetDone = true);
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

  Widget _success(BuildContext context) {
    final c = context.bm;
    return BmScreen(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 22),
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.success.withValues(alpha: 0.18),
                border: Border.all(color: c.success.withValues(alpha: 0.35)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(
                width: 52,
                height: 52,
                child:
                    Icon(Icons.check_rounded, color: c.successText, size: 30),
              ),
            ),
            const SizedBox(height: 18),
            Text('Password updated', style: context.bmText.pageTitle),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                'Password reset successfully.',
                style: TextStyle(
                    color: c.successText, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              "You've been signed out on your other devices.",
              style: context.bmText.caption,
            ),
            const SizedBox(height: 24),
            BmButton(
              label: 'Back to Login',
              onPressed: () => context.go(loginPath),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_resetDone) {
      return _success(context);
    }
    return BmScreen(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            IconButton.filledTonal(
              tooltip: 'Back',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => context.go(loginPath),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const SizedBox(height: 22),
            DecoratedBox(
              decoration: BoxDecoration(
                color: context.bm.amber.withValues(alpha: 0.18),
                border:
                    Border.all(color: context.bm.amber.withValues(alpha: 0.35)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(
                width: 52,
                height: 52,
                child: Icon(
                  Icons.lock_open_rounded,
                  color: context.bm.amberText,
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Forgot password?', style: context.bmText.pageTitle),
            const SizedBox(height: 6),
            Text(
              'Request a reset token, then set a new password for your account.',
              style: context.bmText.body,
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
                  style: TextStyle(
                    color: context.bm.successText,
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
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              BmTextField(
                controller: _passwordController,
                label: 'New password',
                hint: '••••••••',
                icon: Icons.lock_rounded,
                obscureText: !_passwordVisible,
                errorText: _passwordError,
                autofillHints: const <String>[AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _resetPassword(),
                onChanged: (_) {
                  if (_passwordError != null) {
                    setState(() => _passwordError = null);
                  }
                },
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
                    color: context.bm.textTertiary,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              BmButton(
                label: _loading ? 'Saving...' : 'Reset Password',
                // Continue stays disabled until a code is typed (UX-THEME-6)
                onPressed: _loading || _resetTokenController.text.trim().isEmpty
                    ? null
                    : _resetPassword,
              ),
            ],
            const SizedBox(height: 8),
            BmButton(
              label: 'Back to Login',
              variant: BmButtonVariant.ghost,
              onPressed: () => context.go(loginPath),
            ),
          ],
        ),
      ),
    );
  }
}
