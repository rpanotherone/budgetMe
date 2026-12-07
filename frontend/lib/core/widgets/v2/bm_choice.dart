import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';

/// Segmented control (design/v2: Equally / By amount / By %, period pickers). 48 px tall.
class BmSegmented extends StatelessWidget {
  const BmSegmented({
    required this.items,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<String> items;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bm.field,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                label: items[i],
                excludeSemantics: true,
                onTap: () => onChanged(i),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? bm.brand : null,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      items[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: i == selected ? bm.onBrand : bm.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Horizontally scrolling filter chips (Activity filters, export ranges). Each chip is >= 44 px tall.
class BmFilterChips extends StatelessWidget {
  const BmFilterChips({
    required this.items,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<String> items;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                button: true,
                selected: i == selected,
                label: items[i],
                excludeSemantics: true,
                onTap: () => onChanged(i),
                child: InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () => onChanged(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? bm.brand : bm.card,
                      border: Border.all(
                          color: i == selected ? bm.brand : bm.border),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(items[i],
                        style: TextStyle(
                            color:
                                i == selected ? bm.onBrand : bm.textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shared v2 bottom sheet: surfaceHigh, 24 px top radius, grab handle, scrim role.
Future<T?> showBmSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) {
  final bm = context.bm;
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: bm.surfaceHigh,
    barrierColor: bm.scrim,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: ctx.bm.borderStrong,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(title,
                  style: TextStyle(
                      color: ctx.bm.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 12),
            builder(ctx),
          ],
        ),
      ),
    ),
  );
}

/// Labelled switch (Rules, notification settings).
class BmSwitch extends StatelessWidget {
  const BmSwitch({
    required this.value,
    required this.onChanged,
    required this.label,
    super.key,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return Semantics(
      label: label,
      child: Switch(
        value: value,
        onChanged: onChanged,
        activeTrackColor: bm.success,
        activeThumbColor: bm.onBrand,
        inactiveTrackColor: bm.field,
        inactiveThumbColor: bm.textTertiary,
        trackOutlineColor: WidgetStatePropertyAll<Color>(bm.borderStrong),
      ),
    );
  }
}
