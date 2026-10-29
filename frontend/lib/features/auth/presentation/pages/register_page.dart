import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/widgets/brand/bm_logo.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/inputs/bm_text_field.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:budgetme/features/auth/application/auth_session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Pass as `extra` to `context.go('/register', extra: registerLoginExtra)` to open the page in login mode (route paths
/// stay unchanged).
const String registerLoginExtra = 'login';

/// Login form on the register route. A query parameter (not router `extra`) so it survives a web reload.
const String loginPath = '/register?mode=login';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({this.startInLoginMode = false, super.key});

  final bool startInLoginMode;

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  late bool _loginMode =
      widget.startInLoginMode || ref.read(sessionKeptOfflineProvider);
  bool _retrying = false;
  bool _passwordVisible = false;
  String? _formError;
  bool _submitting = false;

  @override
  void didUpdateWidget(RegisterPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Same page instance reused for /register vs /register?mode=login: follow the route.
    if (oldWidget.startInLoginMode != widget.startInLoginMode) {
      _loginMode = widget.startInLoginMode;
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _retryRestore() async {
    setState(() => _retrying = true);
    try {
      // Success flips the session state and the router moves on to /home; failure just keeps this screen.
      await ref.read(authSessionControllerProvider.notifier).retryRestore();
    } finally {
      if (mounted) {
        setState(() => _retrying = false);
      }
    }
  }

  Future<void> _submit() async {
    setState(() {
      _formError = null;
    });

    if (!_loginMode) {
      final passwordLength = _passwordController.text.length;
      if (passwordLength < 8 || passwordLength > 100) {
        setState(() {
          _formError = 'Password must be between 8 and 100 characters.';
        });
        return;
      }
    }

    setState(() {
      _submitting = true;
    });
    try {
      final controller = ref.read(authSessionControllerProvider.notifier);
      if (_loginMode) {
        await controller.login(
          username: _emailController.text,
          password: _passwordController.text,
        );
      } else {
        await controller.register(
          email: _emailController.text,
          password: _passwordController.text,
          fullName: _fullNameController.text,
          phone: _phoneController.text,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _formError = apiErrorMessage(error);
        });
      }
      return;
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
    if (!mounted) {
      return;
    }
    context.go('/home');
  }

  void _clearError() {
    if (_formError == null) {
      return;
    }
    setState(() {
      _formError = null;
    });
  }

  void _onPasswordChanged(String value) {
    _clearError();
    if (!_loginMode) {
      setState(() {});
    }
  }

  _PasswordStrength get _passwordStrength {
    final password = _passwordController.text;
    if (password.isEmpty) {
      return _PasswordStrength(
        label: 'Required',
        value: 0.05,
        color: context.bm.textTertiary,
      );
    }

    var score = 0;
    if (password.length >= 8) {
      score++;
    }
    if (password.length >= 12) {
      score++;
    }
    if (RegExp(r'[A-Z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[a-z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'\d').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
      score++;
    }

    if (password.length < 8) {
      return _PasswordStrength(
        label: 'Too short',
        value: 0.2,
        color: context.bm.danger,
      );
    }
    if (score <= 3) {
      return _PasswordStrength(
        label: 'Weak',
        value: 0.4,
        color: context.bm.danger,
      );
    }
    if (score <= 5) {
      return _PasswordStrength(
        label: 'Good',
        value: 0.7,
        color: context.bm.amber,
      );
    }

    return _PasswordStrength(
      label: 'Strong',
      value: 1,
      color: context.bm.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool loading = _submitting;

    // Session kept but the server was unreachable at startup: show the login form with an explanation.
    ref.listen<bool>(sessionKeptOfflineProvider, (previous, offline) {
      if (offline && !_loginMode) {
        setState(() => _loginMode = true);
      }
    });
    final offline = ref.watch(sessionKeptOfflineProvider);

    return BmScreen(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const BmLogo(),
            if (offline) ...<Widget>[
              _OfflineBanner(retrying: _retrying, onRetry: _retryRestore),
              const SizedBox(height: 20),
            ],
            const SizedBox(height: 28),
            Text(
              _loginMode ? 'Welcome back' : 'Create account',
              style: context.bmText.pageTitle,
            ),
            const SizedBox(height: 4),
            Text(
              _loginMode
                  ? 'Log in with your registered email or phone'
                  : 'Join thousands managing money smarter',
              style: context.bmText.caption,
            ),
            const SizedBox(height: 24),
            if (!_loginMode) ...<Widget>[
              BmTextField(
                controller: _fullNameController,
                label: 'Full name',
                hint: 'Your full name',
                icon: Icons.person_rounded,
                onChanged: (_) => _clearError(),
              ),
              const SizedBox(height: 14),
            ],
            BmTextField(
              controller: _emailController,
              label: _loginMode ? 'Email or phone' : 'Email address',
              hint: 'you@example.com',
              icon: Icons.mail_rounded,
              keyboardType: TextInputType.emailAddress,
              onChanged: (_) => _clearError(),
            ),
            if (!_loginMode) ...<Widget>[
              const SizedBox(height: 14),
              BmTextField(
                controller: _phoneController,
                label: 'Phone number',
                hint: '9876543210',
                prefixText: '+91  ',
                keyboardType: TextInputType.phone,
                onChanged: (_) => _clearError(),
              ),
            ],
            const SizedBox(height: 14),
            BmTextField(
              controller: _passwordController,
              label: 'Password',
              hint: '••••••••',
              icon: Icons.lock_rounded,
              obscureText: !_passwordVisible,
              onChanged: _onPasswordChanged,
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
            if (!_loginMode) ...<Widget>[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Password strength',
                    style: context.bmText.caption,
                  ),
                  Text(
                    _passwordStrength.label,
                    style: TextStyle(
                      color: _passwordStrength.color,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: _passwordStrength.value,
                  minHeight: 6,
                  color: _passwordStrength.color,
                  backgroundColor:
                      context.bm.textPrimary.withValues(alpha: 0.1),
                ),
              ),
            ],
            if (_formError != null) ...<Widget>[
              const SizedBox(height: 16),
              _AuthErrorBanner(message: _formError!),
            ],
            const SizedBox(height: 20),
            BmButton(
              label: loading
                  ? 'Please wait...'
                  : _loginMode
                      ? 'Log In'
                      : 'Create Account',
              onPressed: loading ? null : _submit,
            ),
            const SizedBox(height: 8),
            if (_loginMode)
              BmButton(
                label: 'Forgot Password',
                variant: BmButtonVariant.ghost,
                onPressed: () => context.go('/forgot-password'),
              )
            else
              Center(
                child: Text.rich(
                  TextSpan(
                    text: 'By registering, you agree to our ',
                    children: <InlineSpan>[
                      TextSpan(
                        text: 'Terms',
                        style: TextStyle(color: context.bm.accent),
                      ),
                      TextSpan(text: ' & '),
                      TextSpan(
                        text: 'Privacy Policy',
                        style: TextStyle(color: context.bm.accent),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: context.bmText.caption,
                ),
              ),
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed: loading
                    ? null
                    : () {
                        // The mode lives in the URL (replace, not push: Back must not step through toggles) so a
                        // reload or a shared link keeps it.
                        final router = GoRouter.maybeOf(context);
                        setState(() {
                          _formError = null;
                          if (router == null) {
                            _loginMode =
                                !_loginMode; // no router (isolated widget): local toggle
                          }
                        });
                        router?.replace(_loginMode ? '/register' : loginPath);
                      },
                child: Text(
                  _loginMode
                      ? 'Need an account? Register'
                      : 'Already have an account? Log in',
                  style: TextStyle(
                    color: context.bm.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Center(
              child: TextButton(
                onPressed: loading ? null : () => context.go('/otp'),
                child: Text(
                  'Use OTP instead',
                  style: TextStyle(color: context.bm.textSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthErrorBanner extends StatelessWidget {
  const _AuthErrorBanner({
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.danger.withValues(alpha: 0.12),
        border: Border.all(color: context.bm.danger.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(
              Icons.error_outline_rounded,
              color: context.bm.dangerText,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: context.bm.dangerText,
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PasswordStrength {
  const _PasswordStrength({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.retrying, required this.onRetry});

  final bool retrying;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.bm.warningContainer,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: context.bm.amberText),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Icon(Icons.cloud_off_rounded,
                  color: context.bm.amberText, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Can't reach the server. Your session is kept — retry when you're back online.",
                  style: TextStyle(
                    color: context.bm.onWarningContainer,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
              TextButton(
                onPressed: retrying ? null : onRetry,
                child: Text(retrying ? 'Retrying...' : 'Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
