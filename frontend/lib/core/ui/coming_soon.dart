import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Whether controls for features that are not built yet are shown. Release (store) builds hide them, because both
/// stores reject dead "coming soon" controls; debug and test builds show them. Override with
/// `--dart-define=HIDE_UNFINISHED=true|false`. Mutable only so tests can exercise the store layout.
bool showUnfinishedControls = !const bool.fromEnvironment('HIDE_UNFINISHED', defaultValue: kReleaseMode);

/// Explicit, labelled handler for controls whose backend module is not built yet.
/// Never leave a tappable as a silent no-op: call this instead. Every use is listed in
/// `frontend/UI_PLACEHOLDERS.md`.
void showComingSoon(BuildContext context, String feature) {
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$feature is coming soon')));
}

/// Convenience for `onTap: comingSoon(context, 'X')`.
VoidCallback comingSoon(BuildContext context, String feature) =>
    () => showComingSoon(context, feature);
