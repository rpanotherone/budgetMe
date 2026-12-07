import 'dart:async';

import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/feedback/bm_alert.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Seconds to wait after an HTTP 429: the `Retry-After` header when present, else [fallback]; never below 1 and
/// capped at [max] so a bogus huge value cannot lock the screen for hours.
int rateLimitWaitSeconds(Object? error, {int fallback = 30, int max = 3600}) {
  final fromHeader = retryAfterSeconds(error);
  final seconds = fromHeader ?? fallback;
  if (seconds < 1) return 1;
  return seconds > max ? max : seconds;
}

/// "14:32" (minutes:seconds, zero padded seconds).
String formatMmSs(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Spoken wait, rounded UP to [step] seconds so it changes rarely: "Try again in 14 minutes" / "...in 20 seconds".
String spokenWait(int seconds, {int step = 60}) {
  if (seconds >= 60 && step >= 60) {
    final minutes = (seconds + 59) ~/ 60;
    return '$minutes ${minutes == 1 ? 'minute' : 'minutes'}';
  }
  final rounded = step <= 1 ? seconds : ((seconds + step - 1) ~/ step) * step;
  final capped = rounded > seconds && seconds < step ? seconds : rounded;
  return '$capped ${capped == 1 ? 'second' : 'seconds'}';
}

/// Polite screen-reader announcement (no-op for visual users).
Future<void> announcePolite(BuildContext context, String message) {
  return SemanticsService.sendAnnouncement(
    View.of(context),
    message,
    Directionality.of(context),
    assertiveness: Assertiveness.polite,
  );
}

/// A one-second countdown that survives rebuilds. The owner State calls [dispose]. [onTick] fires every second
/// (call setState there) and [onDone] once when it reaches zero.
class CooldownTimer {
  CooldownTimer({required this.onTick, required this.onDone});

  final VoidCallback onTick;
  final VoidCallback onDone;
  int remaining = 0;
  Timer? _timer;

  bool get active => remaining > 0;

  void start(int seconds) {
    _timer?.cancel();
    remaining = seconds < 1 ? 1 : seconds;
    onTick();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      remaining--;
      if (remaining <= 0) {
        remaining = 0;
        t.cancel();
        onTick();
        onDone();
      } else {
        onTick();
      }
    });
  }

  void cancel() {
    _timer?.cancel();
    remaining = 0;
  }

  void dispose() => _timer?.cancel();
}

/// Amber banner for a throttle (a 429 is not an error): server message, timer icon, announced once as a live
/// region (UX-THEME-4/5).
class BmWarningBanner extends StatelessWidget {
  const BmWarningBanner({required this.message, this.body, super.key});

  /// Bold title line (the whole message when [body] is null).
  final String message;

  /// Optional regular-weight second line, e.g. "Try again in 14 minutes." (UX-THEME-4).
  final String? body;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return BmAlert(
      message: [body, message].whereType<String>().join(". "),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.warningContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.amberText),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(Icons.timer_outlined, color: c.amberText, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    message,
                    style: TextStyle(
                      color: c.onWarningContainer,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (body != null)
                    Text(
                      body!,
                      style: TextStyle(
                        color: c.onWarningContainer,
                        fontSize: 13,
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
}

/// The disabled "Try again in mm:ss" button shown while rate limited. The visible time updates every second; the
/// screen-reader label only changes when its rounded value ([spokenStep] seconds) changes, so there are no
/// per-second announcements.
class BmCountdownButton extends StatelessWidget {
  const BmCountdownButton({
    required this.remaining,
    this.prefix = 'Try again in',
    this.semanticsPrefix = 'Try again in',
    this.spokenStep = 60,
    this.semanticsAction,
    super.key,
  });

  final int remaining;
  final String prefix;
  final String semanticsPrefix;

  /// 60 for the login lockout (once per minute), 10 for the OTP resend.
  final int spokenStep;

  /// For example "Log in" so the spoken label is "Log in. Try again in 14 minutes".
  final String? semanticsAction;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    final spoken =
        '$semanticsPrefix ${spokenWait(remaining, step: spokenStep)}';
    return Semantics(
      button: true,
      enabled: false,
      label: semanticsAction == null ? spoken : '$semanticsAction. $spoken',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: c.field,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.borderStrong),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(Icons.timer_outlined, size: 18, color: c.textSecondary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$prefix ${formatMmSs(remaining)}',
                  textAlign: TextAlign.center,
                  style: context.bmText.body.copyWith(
                    color: c.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
