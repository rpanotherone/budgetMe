import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';

/// Rounded tile with a tinted fill (18 %) and a letter/glyph in the legible tone (design/v2 list rows).
class BmInitialAvatar extends StatelessWidget {
  const BmInitialAvatar({
    required this.text,
    this.tone = BmTone.accent,
    this.size = 40,
    this.icon,
    super.key,
  });

  final String text;
  final BmTone tone;
  final double size;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final fg = bm.glyph(tone);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bm.tone(tone).withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(size * 0.32),
        ),
        child: icon != null
            ? Icon(icon, color: fg, size: size * 0.5)
            : Text(
                text,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.4,
                ),
              ),
      ),
    );
  }
}

/// Tinted-initial list row: avatar, title + subtitle, trailing amount/meta. 56 px min height, tappable when
/// [onTap] is given.
class BmInitialRow extends StatelessWidget {
  const BmInitialRow({
    required this.title,
    required this.initial,
    this.subtitle,
    this.tone = BmTone.accent,
    this.icon,
    this.trailing,
    this.trailingMeta,
    this.trailingColor,
    this.onTap,
    this.divider = true,
    super.key,
  });

  final String title;
  final String initial;
  final String? subtitle;
  final BmTone tone;
  final IconData? icon;
  final String? trailing;
  final String? trailingMeta;
  final Color? trailingColor;
  final VoidCallback? onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            BmInitialAvatar(text: initial, tone: tone, icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: bm.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                  if (subtitle != null)
                    Text(subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.bmText.caption),
                ],
              ),
            ),
            if (trailing != null || trailingMeta != null)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    if (trailing != null)
                      Text(trailing!,
                          style: TextStyle(
                              color: trailingColor ?? bm.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14)),
                    if (trailingMeta != null)
                      Text(trailingMeta!, style: context.bmText.caption),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    final body = DecoratedBox(
      decoration: BoxDecoration(
        border: divider
            ? Border(bottom: BorderSide(color: bm.border))
            : const Border(),
      ),
      child: row,
    );
    if (onTap == null) {
      return MergeSemantics(child: body);
    }
    return BmTap(
      label: <String?>[title, subtitle, trailing, trailingMeta]
          .whereType<String>()
          .join(', '),
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: body,
    );
  }
}

/// Envelope progress row (Budget / Home): name, spent of limit, bar coloured by state (ok / near / over).
/// Server-decided state of an envelope (OK / NEARING the alert threshold / OVER the cap). When given to
/// [BmEnvelopeRow] it replaces the built-in 90% rule, so rows follow each allocation's own 75 / 80 / 90 threshold.
enum BmEnvelopeState { ok, nearing, over }

class BmEnvelopeRow extends StatelessWidget {
  const BmEnvelopeRow({
    required this.name,
    required this.spentLabel,
    required this.limitLabel,
    required this.progress,
    this.tone = BmTone.brand,
    this.state,
    this.color,
    super.key,
  });

  final String name;
  final String spentLabel;
  final String limitLabel;

  /// spent / limit; above 1 means over.
  final double progress;
  final BmTone tone;

  /// Null: colour by [progress] (over above 1, amber from 0.9). Set: colour by this state.
  final BmEnvelopeState? state;

  /// Bar colour while OK (for example the category colour); defaults to the [tone].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final over = state == null ? progress > 1 : state == BmEnvelopeState.over;
    final near = !over &&
        (state == null ? progress >= 0.9 : state == BmEnvelopeState.nearing);
    final barColor =
        over ? bm.danger : (near ? bm.amber : (color ?? bm.tone(tone)));
    final pct = (progress * 100).round();
    return Semantics(
      label: '$name, $spentLabel of $limitLabel, $pct percent'
          '${state == null ? '' : (over ? ', over budget' : (near ? ', nearing the limit' : ''))}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(name,
                      style: TextStyle(
                          color: bm.textPrimary, fontWeight: FontWeight.w700)),
                ),
                Text('$spentLabel / $limitLabel',
                    style: TextStyle(
                        color: over
                            ? bm.dangerText
                            : (near ? bm.amberText : bm.textSecondary),
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress.clamp(0, 1).toDouble(),
                minHeight: 7,
                color: barColor,
                backgroundColor: bm.field,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small stat tile: caption label over a bold value.
class BmStatTile extends StatelessWidget {
  const BmStatTile({
    required this.label,
    required this.value,
    this.valueColor,
    super.key,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bm.card,
          border: Border.all(color: bm.border),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: context.bmText.caption),
            const SizedBox(height: 4),
            Text(value,
                style: TextStyle(
                    color: valueColor ?? bm.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 17)),
          ],
        ),
      ),
    );
  }
}

/// Upper-case section label used across v2 pages.
class BmSectionLabel extends StatelessWidget {
  const BmSectionLabel(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text.toUpperCase(),
                  style: TextStyle(
                      color: context.bm.textTertiary,
                      fontSize: 11,
                      letterSpacing: 0.6,
                      fontWeight: FontWeight.w800)),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
