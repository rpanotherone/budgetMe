import 'package:spenticals/core/widgets/feedback/bm_alert.dart';
import 'package:spenticals/core/widgets/buttons/bm_back_button.dart';
import 'package:spenticals/core/widgets/brand/bm_logo.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/feedback/bm_rate_limit.dart';
import 'package:spenticals/core/widgets/inputs/bm_otp_input.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:spenticals/features/auth/application/auth_session_controller.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class OtpPage extends ConsumerStatefulWidget {
  const OtpPage({super.key});

  /// Resend wait used when the server does not say (matches the backend default of 30 s).
  static const int defaultCooldownSeconds = 30;

  @override
  ConsumerState<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends ConsumerState<OtpPage> {
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  String? _devOtp;
  int? _expiresInSeconds;
  bool _loading = false;
  String? _verifyError;

  /// 429 on send/resend: banner + disabled countdown button, same components as the login lockout.
  String? _throttleMessage;
  bool _throttled = false;

  /// The post-send resend wait (normal, not an error).
  bool _resendWait = false;

  late final CooldownTimer _cooldown = CooldownTimer(
    onTick: () {
      if (mounted) setState(() {});
    },
    onDone: _cooldownDone,
  );

  void _cooldownDone() {
    if (!mounted) return;
    final wasThrottled = _throttled;
    setState(() {
      _throttled = false;
      _throttleMessage = null;
      _resendWait = false;
    });
    announcePolite(
      context,
      wasThrottled
          ? 'You can request a new code now'
          : 'You can resend the code now',
    );
  }

  @override
  void dispose() {
    _cooldown.dispose();
    _destinationController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  bool get _waiting => _cooldown.active;

  Future<void> _sendOtp() async {
    if (_loading || _waiting) {
      return; // double-tap / countdown guard
    }
    await _guard(() async {
      try {
        final response = await ref
            .read(authRepositoryProvider)
            .sendOtp(_destinationController.text);
        setState(() {
          _devOtp = response.devOtp;
          _expiresInSeconds = response.expiresInSeconds;
          _verifyError = null;
          _throttled = false;
          _throttleMessage = null;
          _resendWait = true;
        });
        _cooldown.start(OtpPage.defaultCooldownSeconds);
      } catch (error) {
        if (isTooManyRequests(error)) {
          // The previous code stays valid; only wait. Never a raw error, never treated as offline.
          setState(() {
            _throttled = true;
            _resendWait = false;
            _throttleMessage = apiErrorMessage(error);
          });
          _cooldown.start(rateLimitWaitSeconds(error,
              fallback: OtpPage.defaultCooldownSeconds));
          return;
        }
        rethrow;
      }
    });
  }

  Future<void> _verifyOtp() async {
    if (_loading || _otpController.text.length != 6) {
      return;
    }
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
    }, inlineError: true);
  }

  Future<void> _guard(
    Future<void> Function() action, {
    bool inlineError = false,
  }) async {
    setState(() {
      _loading = true;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        if (inlineError) {
          setState(() => _verifyError = apiErrorMessage(error));
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(apiErrorMessage(error))),
          );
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

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final codeComplete = _otpController.text.length == 6;
    return BmScreen(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // UX-THEME-5 header: back arrow, Spenticals lockup, 48 dp brand shield badge (stacked).
            BmBackButton(
              onPressed: () => context.canPop()
                  ? context.pop()
                  : context.go('/register?mode=login'),
            ),
            const SizedBox(height: 4),
            const BmLogo(),
            const SizedBox(height: 24),
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.brand.withValues(alpha: 0.2),
                border: Border.all(color: c.brand.withValues(alpha: 0.35)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  Icons.verified_user_rounded,
                  color: c.accentText,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(height: 16),
            // v2 title (design/v2/Otp).
            Text('Enter the code', style: context.bmText.pageTitle),
            const SizedBox(height: 4),
            Text(
              'Enter your registered email and request a one-time code.',
              style: context.bmText.caption,
            ),
            const SizedBox(height: 20),
            BmTextField(
              controller: _destinationController,
              label: 'Email address',
              hint: 'you@example.com',
              icon: Icons.mail_rounded,
              autofillHints: const <String>[AutofillHints.username],
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            if (_throttleMessage != null) ...<Widget>[
              BmWarningBanner(message: _throttleMessage!),
              const SizedBox(height: 12),
            ],
            if (_throttled)
              BmCountdownButton(
                remaining: _cooldown.remaining,
                semanticsAction: 'Send OTP',
                spokenStep: 60,
              )
            else
              BmButton(
                label: _loading ? 'Sending...' : 'Send OTP',
                icon: Icons.mark_email_read_rounded,
                onPressed: _loading || _resendWait ? null : _sendOtp,
              ),
            const SizedBox(height: 18),
            Center(
                child: Text('Enter the 6-digit code',
                    style: context.bmText.label)),
            const SizedBox(height: 6),
            BmOtpInput(
              controller: _otpController,
              hasError: _verifyError != null,
              onChanged: (_) {
                if (_verifyError != null) setState(() => _verifyError = null);
                setState(() {});
              },
              onSubmitted: (_) => _verifyOtp(),
            ),
            if (_verifyError != null) ...<Widget>[
              const SizedBox(height: 8),
              // Inline error (UX-THEME-5): centred icon + 12 sp dangerText line under the boxes, announced as an alert.
              BmAlert(
                message: _verifyError!,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(Icons.error_rounded,
                          size: 16, color: c.dangerText),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(_verifyError!,
                          style: TextStyle(
                              color: c.dangerText, fontSize: 12, height: 1.4)),
                    ),
                  ],
                ),
              ),
            ],
            if (_devOtp != null) ...<Widget>[
              const SizedBox(height: 14),
              BmCard(
                child: Text(
                  'Development OTP: $_devOtp',
                  style: TextStyle(
                    color: c.successText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (_expiresInSeconds != null) ...<Widget>[
              if (_devOtp == null) ...<Widget>[
                const SizedBox(height: 12),
                // note-ok (UX-THEME-5): check icon + neutral success line, 12 sp, successText.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(Icons.check_rounded,
                          size: 16, color: c.successText),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'If the account exists, a code was sent. Enter it above.',
                        style: TextStyle(
                            color: c.successText, fontSize: 12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              Text(
                'OTP expires in ${_minutes(_expiresInSeconds!)}',
                style: context.bmText.caption,
              ),
            ],
            const SizedBox(height: 16),
            // aria-disabled look until 6 digits are typed (UX-THEME-5); the handler ignores an incomplete code. The
            // button itself stays tappable so a fast type-then-tap (before the next frame) is never lost.
            Opacity(
              // R4-2: dimmed (inactive) but still 3:1 for the 14 px label in both themes.
              opacity: codeComplete || _loading ? 1 : 0.72,
              child: BmButton(
                label: _loading ? 'Verifying...' : 'Verify OTP',
                onPressed: _loading ? null : _verifyOtp,
              ),
            ),
            const SizedBox(height: 12),
            Center(child: _resendLine(context)),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => context.go('/register?mode=login'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: Text(
                  'Back to login',
                  style: TextStyle(
                      color: c.accentText, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _minutes(int seconds) {
    final m = (seconds / 60).round();
    return m == 1 ? '1 minute' : '$m minutes';
  }

  Widget _resendLine(BuildContext context) {
    final c = context.bm;
    if (_resendWait && _cooldown.active) {
      // label updates (for screen readers) every 10 s; visible time every second
      return Semantics(
        label: 'Resend code in ${spokenWait(_cooldown.remaining, step: 10)}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.timer_outlined, size: 16, color: c.textSecondary),
              const SizedBox(width: 6),
              Text.rich(
                TextSpan(
                  style: TextStyle(
                      color: c.textSecondary, fontWeight: FontWeight.w500),
                  children: <InlineSpan>[
                    const TextSpan(text: 'Resend code in '),
                    TextSpan(
                      text: formatMmSs(_cooldown.remaining),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: <FontFeature>[
                          FontFeature.tabularFigures()
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_throttled) {
      return const SizedBox.shrink();
    }
    return TextButton(
      onPressed: _loading ? null : _sendOtp,
      child: Text(
        'Did not receive it? Resend',
        style: TextStyle(color: c.accentText),
      ),
    );
  }
}
