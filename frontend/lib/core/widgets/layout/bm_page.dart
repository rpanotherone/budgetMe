import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Layout constants shared by every page.
abstract final class BmLayout {
  /// Content column cap on wide screens (web/desktop/tablet): ONE constant for all pages, auth included
  /// (UX-THEME-1 v1.1 / UX-THEME-7; fixes FE-022).
  static const double maxContentWidth = 560;
}

const double bmMaxContentWidth = BmLayout.maxContentWidth;

/// Gap between the status bar and the first header row, used by every page header.
const double bmHeaderTopGap = 12;

/// True when the whole page (header included) should scroll as one: short viewports (landscape phones) and
/// large text (> 1.3x). Pages keep a fixed header above a scrolling list otherwise. No global text-scale clamp.
bool bmScrollWholePage(BuildContext context) {
  final media = MediaQuery.of(context);
  return media.size.height < 560 || media.textScaler.scale(1) > 1.3;
}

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
      color: context.bm.background,
      child: BmWidthCap(
        child: Scaffold(
          backgroundColor: context.bm.surface,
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
    this.backIcon = Icons.arrow_back_rounded,
    this.backTooltip = 'Back',
    this.onBack,
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  /// null = show when the router can pop.
  final bool? showBack;
  final bool bordered;

  /// The single top-left control: arrow "Back" by default; Add Expense uses a "Close" cross.
  final IconData backIcon;
  final String backTooltip;
  final VoidCallback? onBack;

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
        color: context.bm.surface,
        border: bordered
            ? Border(bottom: BorderSide(color: context.bm.border))
            : null,
      ),
      child: Row(
        children: <Widget>[
          if (back)
            IconButton(
              tooltip: backTooltip,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onBack ??
                  () {
                    // Deep-linked / reloaded pages have nothing to pop: fall back to Home.
                    if (GoRouter.of(context).canPop()) {
                      context.pop();
                    } else {
                      context.go('/home');
                    }
                  },
              icon: Icon(backIcon, color: context.bm.textSecondary),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (subtitle != null)
                  Text(subtitle!, style: context.bmText.caption),
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: context.bm.textPrimary,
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
