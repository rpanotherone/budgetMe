import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Marks [child] as an alert for assistive technology (FE-054): the node carries `role="alert"` in the web DOM
/// (the merged text becomes its accessible name) and the [message] is also announced politely through the
/// engine's `aria-live` region when it appears or changes. `liveRegion` is deliberately not used: Flutter web
/// only announces it through the global live region and never puts `aria-live`/`role` on the node itself,
/// and it cannot be combined with `SemanticsRole.alert`.
class BmAlert extends StatefulWidget {
  const BmAlert({required this.message, required this.child, super.key});

  final String message;
  final Widget child;

  @override
  State<BmAlert> createState() => _BmAlertState();
}

class _BmAlertState extends State<BmAlert> {
  @override
  void initState() {
    super.initState();
    _announce();
  }

  @override
  void didUpdateWidget(BmAlert oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) _announce();
  }

  void _announce() {
    final message = widget.message;
    if (message.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      role: SemanticsRole.alert,
      child: widget.child,
    );
  }
}
