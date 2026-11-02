import 'package:budgetme/core/widgets/buttons/bm_back_button.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/features/auth/presentation/pages/register_page.dart'
    show loginPath;
import 'package:budgetme/core/validation/validators.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/feedback/bm_error_banner.dart';
import 'package:budgetme/core/widgets/feedback/bm_password_strength.dart';
import 'package:budgetme/core/widgets/feedback/bm_rate_limit.dart';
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
  String? _formError;
  String? _tokenError;
  String? _lockMessage;
  late final CooldownTimer _lock = CooldownTimer(
    onTick: () {
      if (mounted) setState(() {});
    },
    onDone: () {
      if (!mounted) return;
      setState(() => _lockMessage = null);
      announcePolite(context, 'You can request a reset token again');
    },
  );

  @override
  void dispose() {
    _lock.dispose();
    _destinationController.dispose();
    _resetTokenController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _requestReset() async {
    if (_lock.active) return;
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
      await ref
          .read(authRepositoryProvider)
          .resetPassword(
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
      _formError = null;
      _tokenError = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        if (isTooManyRequests(error)) {
          // A throttle, not a failure (UX-THEME-6): amber banner + disabled countdown button.
          setState(() => _lockMessage = apiErrorMessage(error));
          _lock.start(rateLimitWaitSeconds(error, fallback: 900, max: 3600));
        } else {
          final message = apiErrorMessage(error);
          setState(() {
            _formError = message;
            // invalid / expired token: also marked on the token field (design frame 6)
            if (_resetRequested && message.toLowerCase().contains('token')) {
              _tokenError = message;
            }
          });
        }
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
            BmBackButton(onPressed: () => context.go(loginPath)),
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
                child: Icon(
                  Icons.check_rounded,
                  color: c.successText,
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Password updated', style: context.bmText.pageTitle),
            const SizedBox(height: 8),
            Text(
              "Your password was changed. You can now log in with the new password.",
              style: context.bmText.body,
            ),
            Text(
              "You've been signed out on your other devices.",
              style: context.bmText.body,
            ),
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Row(
                children: <Widget>[
                  Icon(Icons.check_rounded, color: c.successText, size: 18),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Password reset successfully.',
                      style: TextStyle(
                        color: c.successText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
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
            BmBackButton(onPressed: () => context.go(loginPath)),
            const SizedBox(height: 22),
            DecoratedBox(
              decoration: BoxDecoration(
                color: context.bm.amber.withValues(alpha: 0.18),
                border: Border.all(
                  color: context.bm.amber.withValues(alpha: 0.35),
                ),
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
              currentStep: !_resetRequested
                  ? 0
                  : _passwordController.text.isEmpty
                      ? 1
                      : 2,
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
            if (_formError != null && !_resetRequested) ...<Widget>[
              const SizedBox(height: 14),
              BmErrorBanner(message: _formError!),
            ],
            if (_lockMessage != null) ...<Widget>[
              const SizedBox(height: 14),
              BmWarningBanner(
                message: 'Too many reset requests.',
                body: 'Try again in ${spokenWait(_lock.remaining)}.',
              ),
            ],
            const SizedBox(height: 18),
            if (_lock.active)
              BmCountdownButton(
                remaining: _lock.remaining,
                semanticsAction: 'Send reset token',
                spokenStep: 60,
              )
            else
              BmButton(
                label: _loading ? 'Sending...' : 'Send Reset Token',
                loading: _loading && !_resetRequested,
                onPressed: _loading ? null : _requestReset,
              ),
            if (_resetRequested) ...<Widget>[
              const SizedBox(height: 14),
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(Icons.check_rounded,
                          size: 16, color: context.bm.successText),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _devResetToken == null
                            ? 'If the account exists, a reset code was sent. Enter it below.'
                            : 'Development reset token: $_devResetToken',
                        style: TextStyle(
                          color: context.bm.successText,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              BmTextField(
                controller: _resetTokenController,
                label: 'Reset token',
                hint: 'Enter the reset code you received',
                icon: Icons.key_rounded,
                errorText: _tokenError,
                onChanged: (_) => setState(() => _tokenError = null),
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
                onChanged: (_) => setState(() => _passwordError = null),
                trailing: IconButton(
                  tooltip: _passwordVisible ? 'Hide password' : 'Show password',
                  onPressed: () {
                    setState(() {
                      _passwordVisible = !_passwordVisible;
                    });
                  },
                  icon: Icon(
                    _passwordVisible
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: context.bm.textTertiary,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              BmPasswordStrength(password: _passwordController.text),
              if (_formError != null) ...<Widget>[
                const SizedBox(height: 14),
                BmErrorBanner(message: _formError!),
              ],
              const SizedBox(height: 18),
              BmButton(
                label: _loading ? 'Saving...' : 'Reset Password',
                loading: _loading,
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
