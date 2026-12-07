import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/theme/theme_mode_controller.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Row label for the current mode ("System default", "Light", "Dark").
String themeModeLabel(ThemeMode mode) => switch (mode) {
      ThemeMode.system => 'System default',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };

String _modeHelp(ThemeMode mode) => switch (mode) {
      ThemeMode.system => 'Matches your device setting',
      ThemeMode.light => 'Always light',
      ThemeMode.dark => 'Always dark',
    };

/// Opens the Appearance bottom sheet (UX-THEME-2 v1): three radio rows, applies instantly, stays open.
Future<void> showAppearanceSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: context.bm.scrim,
    barrierLabel: 'Close appearance options',
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => const AppearanceSheet(),
  );
}

class AppearanceSheet extends ConsumerStatefulWidget {
  const AppearanceSheet({super.key});

  @override
  ConsumerState<AppearanceSheet> createState() => _AppearanceSheetState();
}

class _AppearanceSheetState extends ConsumerState<AppearanceSheet> {
  bool _saveFailed = false;

  Future<void> _choose(ThemeMode? mode) async {
    if (mode == null) {
      return;
    }
    final view = View.of(context);
    final saved = await ref.read(themeModeProvider.notifier).set(mode);
    if (!mounted) {
      return;
    }
    setState(() => _saveFailed = !saved);
    final message = switch (mode) {
      ThemeMode.light => 'Light theme applied',
      ThemeMode.dark => 'Dark theme applied',
      ThemeMode.system => 'System default theme applied',
    };
    await SemanticsService.sendAnnouncement(
      view,
      message,
      TextDirection.ltr,
      assertiveness: Assertiveness.polite,
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(themeModeProvider);
    final c = context.bm;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: 'Appearance',
      explicitChildNodes: true,
      child: Material(
        color: c.surfaceHigh,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: ExcludeSemantics(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: c.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Semantics(
                      header: true,
                      child:
                          Text('Appearance', style: context.bmText.pageTitle),
                    ),
                  ),
                  BmIconAction(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                'Choose how Spenticals looks. System default follows your device setting.',
                style: context.bmText.body,
              ),
              const SizedBox(height: 12),
              RadioGroup<ThemeMode>(
                groupValue: current,
                onChanged: _choose,
                child: Column(
                  children: <Widget>[
                    for (final mode in ThemeMode.values) ...<Widget>[
                      _ModeRow(mode: mode, selected: mode == current),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
              if (_saveFailed)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.warningContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.amberText),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(Icons.warning_amber_rounded, color: c.amberText),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            "Couldn't save your choice. It's applied for now, but may reset the next time you open Spenticals.",
                            style: TextStyle(color: c.onWarningContainer),
                          ),
                        ),
                      ],
                    ),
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

class _ModeRow extends StatelessWidget {
  const _ModeRow({required this.mode, required this.selected});

  final ThemeMode mode;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.bm;
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      decoration: BoxDecoration(
        color: selected ? c.cardHigh : c.card,
        border: Border.all(
          color: selected ? c.accentText : c.border,
          width: selected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: RadioListTile<ThemeMode>(
          value: mode,
          activeColor: c.accentText,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          // UX-THEME-2: preview thumbnail on the left, radio ring / check circle on the right.
          secondary: _Thumbnail(mode: mode),
          controlAffinity: ListTileControlAffinity.trailing,
          fillColor: selected
              ? WidgetStatePropertyAll<Color>(c.accentText)
              : null,
          radioScaleFactor: 1.15,
          title: Text(
            themeModeLabel(mode),
            style: TextStyle(
              color: c.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(_modeHelp(mode), style: context.bmText.caption),
          // selected state is also shown by a check mark (not colour alone)
          selected: selected,
          selectedTileColor: Colors.transparent,
        ),
      ),
    );
  }
}

/// Fixed preview swatch drawn with the real palettes (not themed itself).
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.mode});

  final ThemeMode mode;

  @override
  Widget build(BuildContext context) {
    Widget half(BmColors c) => Container(
          color: c.surface,
          child: Center(
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle),
            ),
          ),
        );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 44,
          height: 32,
          child: switch (mode) {
            ThemeMode.light => half(BmColors.light),
            ThemeMode.dark => half(BmColors.dark),
            ThemeMode.system => Row(
                children: <Widget>[
                  Expanded(child: half(BmColors.light)),
                  Expanded(child: half(BmColors.dark)),
                ],
              ),
          },
        ),
      ),
    );
  }
}
