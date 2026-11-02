import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/inputs/bm_text_field.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:budgetme/core/widgets/states/bm_states.dart';
import 'package:flutter/material.dart';

/// Maximum category name length, in Unicode code points.
const int maxCategoryNameCodePoints = 100;

final RegExp _meaningful =
    RegExp(r'[\p{L}\p{N}\p{M}\p{S}\p{P}]', unicode: true);
final RegExp _control = RegExp(r'[\p{Cc}\p{Cf}]', unicode: true);

/// Category name (required): not blank, at most 100 code points, no control/invisible characters.
String? validateCategoryName(String? value) {
  final String v = (value ?? '').trim();
  if (v.isEmpty) return 'Enter a category name.';
  if (v.runes.length > maxCategoryNameCodePoints) {
    return 'Name must be at most $maxCategoryNameCodePoints characters.';
  }
  if (_control.hasMatch(v)) {
    return 'Name cannot contain control or invisible characters.';
  }
  if (!_meaningful.hasMatch(v)) {
    return 'Name must include at least one letter or digit.';
  }
  return null;
}

/// Palette keys (stored instead of a hex so light and dark variants both apply; UX-THEME-13 question 1).
const List<(String, String, BmTone)> categoryPalette = <(String, String, BmTone)>[
  ('red', 'Red', BmTone.danger),
  ('amber', 'Amber', BmTone.amber),
  ('green', 'Green', BmTone.success),
  ('lavender', 'Lavender', BmTone.accent),
  ('blue', 'Blue', BmTone.blue),
  ('brand', 'Brand', BmTone.brand),
];

const List<(String, String, IconData)> _icons = <(String, String, IconData)>[
  ('restaurant', 'Restaurant', Icons.restaurant_rounded),
  ('car', 'Car', Icons.directions_car_rounded),
  ('cart', 'Shopping', Icons.shopping_cart_rounded),
  ('home', 'Home', Icons.home_rounded),
  ('health', 'Health', Icons.favorite_rounded),
  ('salary', 'Salary', Icons.payments_rounded),
];

class _Cat {
  const _Cat(this.name, this.caption, this.paise, this.colorKey, this.icon,
      {this.income = false, this.custom = false, this.children = const []});
  final String name;
  final String caption;
  final int? paise;
  final String colorKey;
  final IconData icon;
  final bool income;
  final bool custom;
  final List<_Cat> children;
}

BmTone _tone(String key) => categoryPalette
    .firstWhere((e) => e.$1 == key, orElse: () => categoryPalette.first)
    .$3;

List<_Cat> _seed() => const <_Cat>[
      _Cat('Dining Out', '12 transactions | October', null, 'red',
          Icons.restaurant_rounded,
          children: <_Cat>[
            _Cat('Restaurants', '8 txns', 720000, 'red',
                Icons.local_dining_rounded),
            _Cat('Food Delivery', '4 txns', 200000, 'red',
                Icons.delivery_dining_rounded),
          ]),
      _Cat('Transport', '6 transactions', null, 'lavender',
          Icons.directions_car_rounded,
          children: <_Cat>[
            _Cat('Fuel', 'Monthly fuel spend', 480000, 'lavender',
                Icons.local_gas_station_rounded),
          ]),
      _Cat('Salary', '1 transaction | Oct 1', 8500000, 'green',
          Icons.payments_rounded,
          income: true),
    ];

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key});

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  static const List<String> _tabs = <String>[
    'All',
    'Expense',
    'Income',
    'Custom'
  ];
  int _tab = 0;
  bool _adding = false;
  final List<_Cat> _cats = List<_Cat>.of(_seed());

  List<_Cat> get _visible => _cats.where((c) {
        return switch (_tab) {
          1 => !c.income,
          2 => c.income,
          3 => c.custom,
          _ => true,
        };
      }).toList();

  void _save(_Cat c) => setState(() {
        _cats.add(c);
        _adding = false;
        _tab = 3;
      });

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: 'Categories',
      trailing: BmIconAction(
        icon: Icons.add_rounded,
        tooltip: 'Add category',
        onPressed: () => setState(() => _adding = true),
      ),
      children: <Widget>[
        MasterToggle(
          items: _tabs,
          selectedIndex: _tab,
          onChanged: (i) => setState(() {
            _tab = i;
            _adding = false;
          }),
        ),
        if (_adding)
          _AddForm(
            parents: _cats.where((c) => !c.income).map((c) => c.name).toList(),
            onSave: _save,
            onCancel: () => setState(() => _adding = false),
          )
        else if (_visible.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: BmEmptyState(
              title: 'No custom categories',
              message: 'Create one to track spending your way.',
              icon: Icons.category_rounded,
              actionLabel: 'Add category',
              onAction: () => setState(() => _adding = true),
            ),
          )
        else ...<Widget>[
          for (final _Cat c in _visible) ...<Widget>[
            MasterSectionLabel(c.income ? 'Income' : c.name),
            _CategoryGroup(cat: c),
          ],
          const SizedBox(height: 16),
          BmButton(
            label: 'Add category',
            icon: Icons.add_rounded,
            variant: BmButtonVariant.secondary,
            onPressed: () => setState(() => _adding = true),
          ),
        ],
      ],
    );
  }
}

class _CategoryGroup extends StatelessWidget {
  const _CategoryGroup({required this.cat});
  final _Cat cat;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: <Widget>[
          _CatRow(cat: cat, last: cat.children.isEmpty),
          for (int i = 0; i < cat.children.length; i++)
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: _CatRow(
                  cat: cat.children[i], last: i == cat.children.length - 1),
            ),
        ],
      ),
    );
  }
}

class _CatRow extends StatefulWidget {
  const _CatRow({required this.cat, required this.last});
  final _Cat cat;
  final bool last;

  @override
  State<_CatRow> createState() => _CatRowState();
}

class _CatRowState extends State<_CatRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final _Cat c = widget.cat;
    final Color color = context.bm.glyph(_tone(c.colorKey));
    final Color pillColor = context.bm.tone(_tone(c.colorKey));
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ColoredBox(
        color: _hover ? context.bm.field : Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: MasterIconRow(
            icon: c.icon,
            color: color,
            title: c.name,
            subtitle: c.caption,
            last: widget.last,
            trailing: c.paise != null
                ? BmPill(
                    label: formatInr(c.paise! / 100),
                    color: pillColor)
                : (c.children.isNotEmpty
                    ? Icon(Icons.chevron_right_rounded,
                        color: context.bm.textTertiary)
                    : null),
          ),
        ),
      ),
    );
  }
}

class _AddForm extends StatefulWidget {
  const _AddForm(
      {required this.parents, required this.onSave, required this.onCancel});
  final List<String> parents;
  final ValueChanged<_Cat> onSave;
  final VoidCallback onCancel;

  @override
  State<_AddForm> createState() => _AddFormState();
}

class _AddFormState extends State<_AddForm> {
  final TextEditingController _name = TextEditingController();
  String? _error;
  int _type = 0;
  String _color = 'red';
  String _icon = 'restaurant';
  String? _parent;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final String? err = validateCategoryName(_name.text);
    setState(() => _error = err);
    if (err != null) return;
    widget.onSave(_Cat(_name.text.trim(), 'No transactions yet', null, _color,
        _icons.firstWhere((i) => i.$1 == _icon).$3,
        income: _type == 1, custom: true));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const MasterSectionLabel('Add category'),
        BmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              BmTextField(
                label: 'Category name',
                hint: 'Category name...',
                icon: Icons.edit_rounded,
                controller: _name,
                errorText: _error,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              Text('Type', style: context.bmText.caption),
              const SizedBox(height: 4),
              MasterToggle(
                  items: const <String>['Expense', 'Income'],
                  selectedIndex: _type,
                  onChanged: (i) => setState(() => _type = i)),
              const SizedBox(height: 12),
              Text('Colour', style: context.bmText.caption),
              Semantics(
                container: true,
                label: 'Colour',
                child: Wrap(
                  spacing: 4,
                  children: <Widget>[
                    for (final (String, String, BmTone) p in categoryPalette)
                      _Swatch(
                        label: p.$2,
                        color: context.bm.tone(p.$3),
                        selected: _color == p.$1,
                        onTap: () => setState(() => _color = p.$1),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text('Icon', style: context.bmText.caption),
              Semantics(
                container: true,
                label: 'Icon',
                child: Wrap(
                  spacing: 4,
                  children: <Widget>[
                    for (final (String, String, IconData) i in _icons)
                      _IconChoice(
                        label: i.$2,
                        icon: i.$3,
                        selected: _icon == i.$1,
                        onTap: () => setState(() => _icon = i.$1),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text('Parent category', style: context.bmText.caption),
              const SizedBox(height: 4),
              Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: context.bm.field,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: DropdownButton<String?>(
                  value: _parent,
                  isExpanded: true,
                  underline: const SizedBox.shrink(),
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('None (top level)')),
                    for (final String p in widget.parents)
                      DropdownMenuItem<String?>(value: p, child: Text(p)),
                  ],
                  onChanged: (v) => setState(() => _parent = v),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Full-width controls; both buttons are 48 dp tall (FE-062).
        BmButton(label: 'Save Category', onPressed: _submit),
        const SizedBox(height: 8),
        BmButton(
            label: 'Cancel',
            variant: BmButtonVariant.ghost,
            onPressed: widget.onCancel),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(
      {required this.label,
      required this.color,
      required this.selected,
      required this.onTap});
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: BmTap(
        label: label,
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(color: context.bm.accentText, width: 3)
                    : null,
              ),
              child: selected
                  ? Icon(Icons.check_rounded,
                      size: 18, color: context.bm.background)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice(
      {required this.label,
      required this.icon,
      required this.selected,
      required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: BmTap(
        label: label,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: selected ? context.bm.brandContainer : context.bm.field,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: selected
                    ? Border.all(color: context.bm.accentText, width: 2)
                    : null,
              ),
              child: Icon(icon,
                  size: 22,
                  color: selected
                      ? context.bm.accentText
                      : context.bm.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}
