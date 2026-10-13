import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Content width cap for wide screens (web/desktop/tablet).
const double bmMaxContentWidth = 520;

/// Gap between the status bar and the first header row, used by every page header.
const double bmHeaderTopGap = 12;

/// Centres [child] and limits it to [maxWidth].
class BmWidthCap extends StatelessWidget {
  const BmWidthCap({
    required this.child,
    this.maxWidth = bmMaxContentWidth,
    super.key,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final width = c.maxWidth > maxWidth ? maxWidth : c.maxWidth;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            height: c.hasBoundedHeight ? c.maxHeight : null,
            child: child,
          ),
        );
      },
    );
  }
}

/// The shared page scaffold: a Scaffold capped at [bmMaxContentWidth] and centred on wide screens. Use for every
/// non-auth page. Put the FAB in [floatingActionButton] and the nav in [bottomNavigationBar] (not in the body) so
/// the FAB floats above the nav and the cap applies to both.
class BmPage extends StatelessWidget {
  const BmPage({
    required this.body,
    this.floatingActionButton,
    this.bottomNavigationBar,
    super.key,
  });

  final Widget body;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.midnight,
      child: BmWidthCap(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          floatingActionButton: floatingActionButton,
          bottomNavigationBar: bottomNavigationBar,
          body: body,
        ),
      ),
    );
  }
}

/// Shared page header: consistent top padding below the status bar, back button (shown automatically when the
/// page was pushed and can pop), title, optional subtitle and trailing actions.
class BmPageHeader extends StatelessWidget {
  const BmPageHeader({
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    this.showBack,
    this.bordered = true,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// null = show when the router can pop.
  final bool? showBack;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final canPop = GoRouter.maybeOf(context)?.canPop() ?? false;
    final back = showBack ?? canPop;
    return Container(
      padding: EdgeInsets.fromLTRB(
        back ? 4 : 16,
        MediaQuery.paddingOf(context).top + bmHeaderTopGap,
        8,
        8,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: bordered
            ? const Border(bottom: BorderSide(color: AppColors.border))
            : null,
      ),
      child: Row(
        children: <Widget>[
          if (back)
            IconButton(
              tooltip: 'Back',
              onPressed: () => context.pop(),
              icon: const Icon(Icons.arrow_back_rounded,
                  color: AppColors.textSecondary),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (subtitle != null)
                  Text(subtitle!, style: AppTextStyles.caption),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
