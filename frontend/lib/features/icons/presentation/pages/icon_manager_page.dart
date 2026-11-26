import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class IconManagerPage extends StatefulWidget {
  const IconManagerPage({super.key});

  @override
  State<IconManagerPage> createState() => _IconManagerPageState();
}

class _IconManagerPageState extends State<IconManagerPage> {
  int _icon = 0;
  int _color = 1; // brand (index 0 is chartBlue)

  @override
  Widget build(BuildContext context) {
    final icons = <IconData>[
      Icons.restaurant_rounded,
      Icons.delivery_dining_rounded,
      Icons.shopping_cart_rounded,
      Icons.directions_car_rounded,
      Icons.monitor_heart_rounded,
      Icons.home_rounded,
      Icons.business_rounded,
      Icons.flight_rounded,
      Icons.tv_rounded,
      Icons.menu_book_rounded,
      Icons.paid_rounded,
      Icons.card_giftcard_rounded,
      // v2 (design/v2/IconManager): 18 icons.
      Icons.local_cafe_rounded,
      Icons.music_note_rounded,
      Icons.bolt_rounded,
      Icons.local_hospital_rounded,
      Icons.local_gas_station_rounded,
      Icons.sports_soccer_rounded,
    ];
    final colors = context.bm.chartPalette;

    return MasterPageShell(
      title: 'Edit category',
      subtitle: 'Icon and colour',
      children: <Widget>[
        _PreviewCard(icon: icons[_icon], color: colors[_color]),
        const SizedBox(height: 12),
        ComingSoonTap(
          label: 'Search icons',
          child: SizedBox(
            width: double.infinity,
            child: BmCard(
              child: Row(
                children: <Widget>[
                  Icon(Icons.search_rounded, color: context.bm.textTertiary),
                  SizedBox(width: 8),
                  Text('Search icons...',
                      style: TextStyle(color: context.bm.textTertiary)),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            BmPill(label: 'All', color: context.bm.brand),
            ComingSoonTap(
                label: 'Food icons',
                borderRadius: BorderRadius.all(Radius.circular(999)),
                child: BmPill(label: 'Food', color: context.bm.textSecondary)),
            ComingSoonTap(
                label: 'Finance icons',
                borderRadius: BorderRadius.all(Radius.circular(999)),
                child:
                    BmPill(label: 'Finance', color: context.bm.textSecondary)),
            ComingSoonTap(
                label: 'Transport icons',
                borderRadius: BorderRadius.all(Radius.circular(999)),
                child: BmPill(
                    label: 'Transport', color: context.bm.textSecondary)),
            ComingSoonTap(
                label: 'Home icons',
                borderRadius: BorderRadius.all(Radius.circular(999)),
                child: BmPill(label: 'Home', color: context.bm.textSecondary)),
          ],
        ),
        const MasterSectionLabel('Icon'),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: icons.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemBuilder: (context, index) {
            final bool selected = index == _icon;
            return BmTap(
              label: 'Icon ${index + 1}${selected ? ', selected' : ''}',
              onTap: () => setState(() => _icon = index),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: selected ? context.bm.brand : context.bm.card,
                  border: Border.all(
                    color: selected ? context.bm.onBrand : context.bm.border,
                    width: selected ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  icons[index],
                  color:
                      selected ? context.bm.onBrand : context.bm.textSecondary,
                  size: 20,
                ),
              ),
            );
          },
        ),
        const MasterSectionLabel('Colour'),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: colors
              .asMap()
              .entries
              .map<Widget>(
                (entry) => BmTap(
                  label:
                      'Color ${entry.key + 1}${entry.key == _color ? ', selected' : ''}',
                  onTap: () => setState(() => _color = entry.key),
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: entry.value,
                      border: Border.all(
                        color: entry.key == _color
                            ? context.bm.textPrimary
                            : context.bm.border,
                        width: entry.key == _color ? 2 : 1,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                    ),
                  ),
                ),
              )
              .toList()
            ..add(
              ComingSoonTap(
                label: 'Custom color',
                borderRadius: BorderRadius.circular(AppRadius.xs),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: context.bm.card,
                    border: Border.all(color: context.bm.border),
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child:
                      Icon(Icons.add_rounded, color: context.bm.textTertiary),
                ),
              ),
            ),
        ),
        const SizedBox(height: 18),
        BmButton(
          label: 'Use this icon',
          onPressed: () {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                  const SnackBar(content: Text('Icon and colour updated')));
            if (GoRouter.of(context).canPop()) {
              context.pop();
            } else {
              context.go('/categories');
            }
          },
        ),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 24,
            backgroundColor: color,
            child: Icon(icon, color: context.bm.onBrand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Dining Out',
                    style: TextStyle(
                        color: context.bm.textPrimary,
                        fontWeight: FontWeight.w900)),
                Text('Preview',
                    style: TextStyle(
                        color: context.bm.textSecondary, fontSize: 11)),
              ],
            ),
          ),
          Icon(Icons.check_circle_rounded, color: context.bm.success),
        ],
      ),
    );
  }
}
