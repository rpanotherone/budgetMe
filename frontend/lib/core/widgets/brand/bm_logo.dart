import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class BmLogo extends StatelessWidget {
  const BmLogo({
    this.compact = false,
    super.key,
  });

  final bool compact;

  @override
  Widget build(BuildContext context) {
    // One name for the whole lockup (mark + wordmark), announced once as an image.
    return Semantics(
      label: 'BudgetMe',
      image: true,
      excludeSemantics: true,
      child: _lockup(context),
    );
  }

  Widget _lockup(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const BmLogoMark(size: 32),
        if (!compact) ...<Widget>[
          const SizedBox(width: 10),
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: 'Budget',
                  style: TextStyle(
                    color: context.bm.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextSpan(
                  text: 'Me',
                  style: TextStyle(
                    // lavender on dark, the brand purple on light (UX-THEME-3)
                    color: Theme.of(context).brightness == Brightness.dark
                        ? context.bm.accent
                        : context.bm.brand,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class BmLogoMark extends StatelessWidget {
  const BmLogoMark({
    this.size = 40,
    super.key,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/images/budgetme_logo_mark.svg',
      width: size,
      height: size,
    );
  }
}
