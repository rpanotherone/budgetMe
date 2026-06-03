import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/brand/bm_logo.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/inputs/bm_text_field.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:budgetme/features/auth/application/auth_session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _loginMode = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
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

    final state = ref.read(authSessionControllerProvider);
    if (!mounted) {
      return;
    }
    if (state.hasError) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(state.error.toString())),
      );
      return;
    }
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionControllerProvider);
    final bool loading = session.isLoading;

    return BmScreen(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const BmLogo(),
            const SizedBox(height: 28),
            Text(
              _loginMode ? 'Welcome back' : 'Create account',
              style: AppTextStyles.pageTitle,
            ),
            const SizedBox(height: 4),
            Text(
              _loginMode
                  ? 'Log in with your registered email or phone'
                  : 'Join thousands managing money smarter',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 24),
            if (!_loginMode) ...<Widget>[
              BmTextField(
                controller: _fullNameController,
                label: 'Full name',
                hint: 'Rahul Sharma',
                icon: Icons.person_rounded,
              ),
              const SizedBox(height: 14),
            ],
            BmTextField(
              controller: _emailController,
              label: _loginMode ? 'Email or phone' : 'Email address',
              hint: _loginMode ? 'rahul@email.com' : 'rahul@email.com',
              icon: Icons.mail_rounded,
              keyboardType: TextInputType.emailAddress,
            ),
            if (!_loginMode) ...<Widget>[
              const SizedBox(height: 14),
              BmTextField(
                controller: _phoneController,
                label: 'Phone number',
                hint: '9876543210',
                prefixText: '+91  ',
                keyboardType: TextInputType.phone,
              ),
            ],
            const SizedBox(height: 14),
            BmTextField(
              controller: _passwordController,
              label: 'Password',
              hint: '••••••••',
              icon: Icons.lock_rounded,
              obscureText: true,
              trailing: const Icon(
                Icons.visibility_off_rounded,
                color: AppColors.textTertiary,
                size: 18,
              ),
            ),
            if (!_loginMode) ...<Widget>[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const <Widget>[
                  Text('Password strength', style: AppTextStyles.caption),
                  Text(
                    'Strong',
                    style: TextStyle(
                      color: AppColors.success,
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
                  value: 0.85,
                  minHeight: 6,
                  color: AppColors.success,
                  backgroundColor: AppColors.textPrimary.withValues(alpha: 0.1),
                ),
              ),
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
                    children: const <InlineSpan>[
                      TextSpan(
                        text: 'Terms',
                        style: TextStyle(color: AppColors.lavender),
                      ),
                      TextSpan(text: ' & '),
                      TextSpan(
                        text: 'Privacy Policy',
                        style: TextStyle(color: AppColors.lavender),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption,
                ),
              ),
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed: loading
                    ? null
                    : () {
                        setState(() {
                          _loginMode = !_loginMode;
                        });
                      },
                child: Text(
                  _loginMode
                      ? 'Need an account? Register'
                      : 'Already have an account? Log in',
                  style: const TextStyle(
                    color: AppColors.lavender,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Center(
              child: TextButton(
                onPressed: loading ? null : () => context.go('/otp'),
                child: const Text(
                  'Use OTP instead',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
