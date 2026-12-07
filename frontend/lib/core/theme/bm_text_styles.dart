import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';

/// Shared text styles whose colours come from the current theme's [BmColors] (replaces the old const
/// `AppTextStyles`). Use `context.bmText.caption` etc.
@immutable
class BmTextStyles {
  const BmTextStyles(this.colors);

  final BmColors colors;

  TextStyle get title => TextStyle(
        color: colors.textPrimary,
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.18,
      );

  TextStyle get pageTitle => TextStyle(
        color: colors.textPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        height: 1.2,
      );

  TextStyle get sectionTitle => TextStyle(
        color: colors.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      );

  TextStyle get body => TextStyle(
        color: colors.textSecondary,
        fontSize: 14,
        height: 1.5,
      );

  // R3-4: semi-bold so 12 px captions keep 4.5:1 once anti-aliased.
  TextStyle get caption => TextStyle(
        color: colors.textTertiary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1.4,
      );

  TextStyle get label => TextStyle(
        color: colors.textSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      );
}

extension BmTextContext on BuildContext {
  BmTextStyles get bmText => BmTextStyles(bm);
}
