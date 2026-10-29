import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'dart:async';

import 'package:budgetme/core/network/api_error_message.dart';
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

  /// Seconds left before another code may be requested (0 = allowed). Starts after every successful send and, on a
  /// 429, from the server's Retry-After.
  int _cooldown = 0;
  String? _cooldownNotice;
  Timer? _timer;

  /// Resend wait used when the server does not say (matches the backend default).
  static const int defaultCooldownSeconds = 30;

  void _startCooldown(int seconds, {String? notice}) {
    _timer?.cancel();
    setState(() {
      _cooldown = seconds;
      _cooldownNotice = notice;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() {
          _cooldown = 0;
          _cooldownNotice = null;
        });
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _destinationController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (_cooldown > 0) {
      return;
    }
    await _guard(() async {
      try {
        final response = await ref
            .read(authRepositoryProvider)
            .sendOtp(_destinationController.text);
        setState(() {
          _devOtp = response.devOtp;
          _expiresInSeconds = response.expiresInSeconds;
        });
        _startCooldown(defaultCooldownSeconds);
      } catch (error) {
        if (isTooManyRequests(error)) {
          // The previous code is still valid; just wait. Use the server's wording and wait time.
          _startCooldown(
            retryAfterSeconds(error) ?? defaultCooldownSeconds,
            notice: apiErrorMessage(error),
          );
          return;
        }
        rethrow;
      }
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
                color: context.bm.brand.withValues(alpha: 0.2),
                border:
                    Border.all(color: context.bm.brand.withValues(alpha: 0.35)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  Icons.verified_user_rounded,
                  color: context.bm.accent,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Verify your login', style: context.bmText.pageTitle),
            const SizedBox(height: 6),
            Text(
              'Enter your registered email or phone and request a one-time code.',
              style: context.bmText.caption,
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
              label: _loading
                  ? 'Sending...'
                  : (_cooldown > 0
                      ? 'Send OTP (wait ${_cooldown}s)'
                      : 'Send OTP'),
              icon: Icons.sms_rounded,
              onPressed: _loading || _cooldown > 0 ? null : _sendOtp,
            ),
            if (_cooldownNotice != null) ...<Widget>[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  _cooldownNotice!,
                  style: TextStyle(color: context.bm.amber, fontSize: 12),
                ),
              ),
            ],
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
                  style: TextStyle(
                    color: context.bm.successText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (_expiresInSeconds != null) ...<Widget>[
              if (_devOtp == null) ...<Widget>[
                Text(
                  'If the account exists, a code was sent. Enter it above.',
                  style: context.bmText.caption,
                ),
              ],
              const SizedBox(height: 12),
              Text(
                'OTP expires in ${(_expiresInSeconds! / 60).round()} minutes',
                style: context.bmText.caption,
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
                onPressed: _loading || _cooldown > 0 ? null : _sendOtp,
                child: Text(
                  _cooldown > 0
                      ? 'Resend available in ${_cooldown}s'
                      : 'Did not receive it? Resend',
                  style: TextStyle(
                    color: _cooldown > 0
                        ? context.bm.textTertiary
                        : context.bm.accent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
