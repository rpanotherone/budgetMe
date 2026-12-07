import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Centered icon + title + message (+ optional action). Used for "nothing here yet" states.
class BmEmptyState extends StatelessWidget {
  const BmEmptyState({
    required this.title,
    this.message,
    this.icon = Icons.inbox_rounded,
    this.actionLabel,
    this.onAction,
    this.muted = false,
    this.primaryAction = false,
    super.key,
  });

  final String title;
  final String? message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Neutral (textTertiary) icon instead of the accent one, as the Transactions empty / no-results frames show.
  final bool muted;

  /// Filled (primary) action button instead of the outlined one.
  final bool primaryAction;

  @override
  Widget build(BuildContext context) {
    return _StateBody(
      icon: icon,
      iconColor: muted ? context.bm.textTertiary : context.bm.accent,
      title: title,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
      primaryAction: primaryAction,
    );
  }
}

/// Error state with a Retry button.
class BmErrorState extends StatelessWidget {
  const BmErrorState({
    this.title = 'Something went wrong',
    this.message,
    this.onRetry,
    super.key,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return _StateBody(
      icon: Icons.error_outline_rounded,
      iconColor: context.bm.danger,
      title: title,
      message: message,
      actionLabel: onRetry == null ? null : 'Retry',
      onAction: onRetry,
      isError: true,
    );
  }
}

class _StateBody extends StatelessWidget {
  const _StateBody({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
    this.isError = false,
    this.primaryAction = false,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;
  final bool primaryAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Semantics(
          liveRegion: isError,
          container: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, color: iconColor, size: 44),
              const SizedBox(height: 12),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.bm.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  )),
              if (message != null) ...<Widget>[
                const SizedBox(height: 6),
                Text(message!,
                    textAlign: TextAlign.center, style: context.bmText.body),
              ],
              if (actionLabel != null && onAction != null) ...<Widget>[
                const SizedBox(height: 16),
                BmButton(
                  label: actionLabel!,
                  onPressed: onAction,
                  fullWidth: false,
                  variant: primaryAction
                      ? BmButtonVariant.primary
                      : BmButtonVariant.secondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A placeholder block with a simple opacity pulse. The pulse is skipped (static block) when the platform asks
/// for reduced motion (`MediaQuery.disableAnimations`).
class BmSkeleton extends StatefulWidget {
  const BmSkeleton({
    this.width,
    this.height = 14,
    this.radius = 8,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<BmSkeleton> createState() => _BmSkeletonState();
}

class _BmSkeletonState extends State<BmSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _animating = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce && _animating) {
      _controller
        ..stop()
        ..value = 0;
      _animating = false;
    } else if (!reduce && !_animating) {
      _controller.repeat(reverse: true);
      _animating = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = 0.08 + 0.08 * _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: context.bm.textPrimary.withValues(alpha: alpha),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// A list-shaped loading placeholder: [rows] skeleton rows, announced as "Loading".
class BmLoading extends StatelessWidget {
  const BmLoading({this.rows = 4, this.label = 'Loading', super.key});

  final int rows;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      container: true,
      liveRegion: true,
      child: ExcludeSemantics(
        // R3-3: in a short area (small screen, large text) the skeleton clips instead of overflowing.
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: <Widget>[
              for (var i = 0; i < rows; i++)
                const Padding(
                  padding: EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: <Widget>[
                      BmSkeleton(width: 38, height: 38, radius: 10),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            BmSkeleton(height: 12),
                            SizedBox(height: 8),
                            BmSkeleton(width: 120, height: 10),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Maps an [AsyncValue] to loading / error / empty / data.
///
/// * loading: [loading] or a default [BmLoading]
/// * error: [BmErrorState] with the user-facing message from `apiErrorMessage` and [onRetry]
/// * empty: [empty] (default [BmEmptyState]) when [isEmpty] returns true for the data
/// * data: [data]
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    required this.value,
    required this.data,
    this.onRetry,
    this.isEmpty,
    this.empty,
    this.loading,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final bool Function(T data)? isEmpty;
  final Widget? empty;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => loading ?? const BmLoading(),
      error: (error, _) => BmErrorState(
        message: apiErrorMessage(error),
        onRetry: onRetry,
      ),
      data: (d) {
        if (isEmpty != null && isEmpty!(d)) {
          return empty ?? const BmEmptyState(title: 'Nothing here yet');
        }
        return data(d);
      },
    );
  }
}
