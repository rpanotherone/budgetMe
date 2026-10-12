import 'package:budgetme/core/network/api_error_message.dart';
import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/inputs/bm_text_field.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:budgetme/features/auth/application/auth_session_controller.dart';
import 'package:budgetme/features/auth/data/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class OtpPage extends ConsumerStatefulWidget {
  const OtpPage({super.key});

  @override
  ConsumerState<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends ConsumerState<OtpPage> {
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  String? _devOtp;
  int? _expiresInSeconds;
  bool _loading = false;

  @override
  void dispose() {
    _destinationController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    await _guard(() async {
      final response = await ref
          .read(authRepositoryProvider)
          .sendOtp(_destinationController.text);
      setState(() {
        _devOtp = response.devOtp;
        _expiresInSeconds = response.expiresInSeconds;
      });
    });
  }

  Future<void> _verifyOtp() async {
    await _guard(() async {
      final loggedIn =
          await ref.read(authSessionControllerProvider.notifier).loginWithOtp(
                destination: _destinationController.text,
                otp: _otpController.text,
              );
      if (mounted) {
        if (loggedIn) {
          context.go('/home');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text(
                    'OTP verified. Account login is not available for this destination yet.')),
          );
        }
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
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.brand.withValues(alpha: 0.2),
                border:
                    Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  Icons.verified_user_rounded,
                  color: AppColors.lavender,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Verify your login', style: AppTextStyles.pageTitle),
            const SizedBox(height: 6),
            const Text(
              'Enter your registered email or phone and request a one-time code.',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 24),
            BmTextField(
              controller: _destinationController,
              label: 'Email or phone',
              hint: 'you@example.com',
              icon: Icons.mail_rounded,
            ),
            const SizedBox(height: 14),
            BmButton(
              label: _loading ? 'Sending...' : 'Send OTP',
              icon: Icons.sms_rounded,
              onPressed: _loading ? null : _sendOtp,
            ),
            const SizedBox(height: 18),
            BmTextField(
              controller: _otpController,
              label: 'OTP',
              hint: '123456',
              icon: Icons.password_rounded,
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 14),
            if (_devOtp != null)
              BmCard(
                child: Text(
                  'Development OTP: $_devOtp',
                  style: const TextStyle(
                    color: Color(0xFF6EE7B7),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (_expiresInSeconds != null) ...<Widget>[
              if (_devOtp == null) ...<Widget>[
                const Text(
                  'If the account exists, a code was sent. Enter it above.',
                  style: AppTextStyles.caption,
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'OTP expires in ${(_expiresInSeconds! / 60).round()} minutes',
                style: AppTextStyles.caption,
              ),
            ],
            const SizedBox(height: 20),
            BmButton(
              label: _loading ? 'Verifying...' : 'Verify OTP',
              onPressed: _loading ? null : _verifyOtp,
            ),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: _loading ? null : _sendOtp,
                child: const Text(
                  'Did not receive it? Resend',
                  style: TextStyle(color: AppColors.lavender),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
