import 'dart:async';

import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/brand/bm_logo.dart';
import 'package:flutter/material.dart';

/// Startup gate shown while the stored session is being restored (UX-THEME-3): gradient hero, mark, wordmark,
/// ring spinner and a live caption that changes after about 8 seconds.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  Timer? _slow;
  bool _slowShown = false;

  @override
  void initState() {
    super.initState();
    _slow = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _slowShown = true);
    });
  }

  @override
  void dispose() {
    _slow?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              c.backgroundGradientStart,
              c.backgroundGradientEnd,
            ],
            stops: const <double>[0, 0.62],
          ),
        ),
        child: SizedBox.expand(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const BmLogoMark(size: 72),
                const SizedBox(height: 14),
                Text.rich(
                  TextSpan(
                    text: 'Spent',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                    children: <InlineSpan>[
                      TextSpan(
                        text: 'icals',
                        style: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? c.accent
                              : c.brand,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: c.accentText,
                    backgroundColor: c.field,
                    semanticsLabel: 'Loading',
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _slowShown
                        ? 'Taking longer than usual. Still trying...'
                        : 'Restoring your session...',
                    textAlign: TextAlign.center,
                    style: context.bmText.caption,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
