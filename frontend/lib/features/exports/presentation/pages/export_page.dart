import 'package:spenticals/core/widgets/v2/bm_choice.dart';
import 'package:spenticals/features/exports/data/export_repository.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExportPage extends ConsumerStatefulWidget {
  const ExportPage({super.key});

  @override
  ConsumerState<ExportPage> createState() => _ExportPageState();
}

const List<(String, String, IconData)> _formats = <(String, String, IconData)>[
  ('CSV', 'Any app', Icons.table_chart_rounded),
  ('Excel', '.xlsx', Icons.grid_on_rounded),
  ('PDF', 'Printable', Icons.picture_as_pdf_rounded),
];

class _ExportPageState extends ConsumerState<ExportPage> {
  int _range = 2; // Last 3 months (design default)
  int _format = 1; // Excel (design default)

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final first = DateTime(now.year, now.month);
    final last = DateTime(now.year, now.month + 1, 0);
    return MasterPageShell(
      title: 'Export transactions',
      children: <Widget>[
        const MasterSectionLabel('Date range'),
        BmFilterChips(
          items: exportRanges,
          selected: _range,
          onChanged: (i) => setState(() => _range = i),
        ),
        const MasterSectionLabel('Format'),
        Row(
          children: <Widget>[
            for (var i = 0; i < _formats.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                  child: _FormatCard(
                      icon: _formats[i].$3,
                      title: _formats[i].$1,
                      subtitle: _formats[i].$2,
                      color: context.bm.accent,
                      selected: i == _format,
                      onTap: () => setState(() => _format = i))),
            ],
          ],
        ),
        const MasterSectionLabel('Include'),
        const _OptionsCard(),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
                child: _DateBox(label: 'From', value: dayMonthYear(first))),
            const SizedBox(width: 10),
            Expanded(child: _DateBox(label: 'To', value: dayMonthYear(last))),
          ],
        ),
        const MasterSectionLabel('Share via'),
        const _ShareGrid(),
        const SizedBox(height: 16),
        _Summary(
          estimate: ref.watch(exportEstimateProvider(_range)).valueOrNull,
          format: _formats[_format].$1,
        ),
      ],
    );
  }
}

class _FormatCard extends StatelessWidget {
  const _FormatCard(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.color,
      required this.onTap,
      this.selected = false});

  final VoidCallback onTap;

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: BmTap(
        label: '$title format',
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(width: double.infinity, child: _card(context)),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final bm = context.bm;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: selected ? bm.brandContainer : bm.card,
        border: Border.all(
            color: selected ? bm.accent : bm.border, width: selected ? 2 : 1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: bm.glyphOn(color), size: 26),
          const SizedBox(height: 8),
          Text(title,
              style: TextStyle(
                  color: context.bm.textPrimary, fontWeight: FontWeight.w900)),
          Text(subtitle,
              style: TextStyle(color: context.bm.textSecondary, fontSize: 11)),
        ],
      ),
    );
  }
}

class _OptionsCard extends StatelessWidget {
  const _OptionsCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: const <Widget>[
          _OptionRow(text: 'Expenses', enabled: true),
          _OptionRow(text: 'Income', enabled: true),
          _OptionRow(text: 'Group splits', enabled: true),
          _OptionRow(text: 'Receipt links', enabled: false),
        ],
      ),
    );
  }
}

class _OptionRow extends StatefulWidget {
  const _OptionRow({required this.text, required this.enabled});

  final String text;
  final bool enabled;

  @override
  State<_OptionRow> createState() => _OptionRowState();
}

class _OptionRowState extends State<_OptionRow> {
  late bool enabled = widget.enabled;
  String get text => widget.text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(enabled ? Icons.check_rounded : Icons.close_rounded,
            color: enabled ? context.bm.success : context.bm.textTertiary),
        const SizedBox(width: 10),
        Expanded(
            child: Text(text,
                style: TextStyle(
                    color: enabled
                        ? context.bm.textPrimary
                        : context.bm.textSecondary))),
        MergeSemantics(
          child: Semantics(
            label: 'Include $text',
            child: Switch(
              value: enabled,
              onChanged: (v) => setState(() => enabled = v),
            ),
          ),
        ),
      ],
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ComingSoonTap(
      label: '$label date',
      child: SizedBox(width: double.infinity, child: _card(context)),
    );
  }

  Widget _card(BuildContext context) {
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label,
              style: TextStyle(color: context.bm.textTertiary, fontSize: 11)),
          const SizedBox(height: 6),
          Row(children: <Widget>[
            Icon(Icons.calendar_month_rounded,
                color: context.bm.textSecondary, size: 18),
            const SizedBox(width: 6),
            Expanded(
                child: Text(value,
                    style:
                        TextStyle(color: context.bm.textPrimary, fontSize: 12)))
          ]),
        ],
      ),
    );
  }
}

class _ShareGrid extends StatelessWidget {
  const _ShareGrid();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
            child: _ShareItem(
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                color: context.bm.success)),
        SizedBox(width: 8),
        Expanded(
            child: _ShareItem(
                icon: Icons.mail_rounded,
                label: 'Email',
                color: context.bm.textSecondary)),
        SizedBox(width: 8),
        Expanded(
            child: _ShareItem(
                icon: Icons.download_rounded,
                label: 'Download',
                color: context.bm.textSecondary)),
        SizedBox(width: 8),
        Expanded(
            child: _ShareItem(
                icon: Icons.link_rounded,
                label: 'Copy link',
                color: context.bm.textSecondary)),
      ],
    );
  }
}

class _ShareItem extends StatelessWidget {
  const _ShareItem(
      {required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ComingSoonTap(
      label: 'Share via $label',
      child: SizedBox(width: double.infinity, child: _card(context)),
    );
  }

  Widget _card(BuildContext context) {
    return BmCard(
      child: Column(children: <Widget>[
        Icon(icon, color: color),
        const SizedBox(height: 6),
        Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w800))
      ]),
    );
  }
}

/// v2 summary: "142 transactions · about 48 KB" and the Download button (stub: confirmation only).
class _Summary extends StatelessWidget {
  const _Summary({required this.estimate, required this.format});

  final ExportEstimate? estimate;
  final String format;

  @override
  Widget build(BuildContext context) {
    final e = estimate;
    return Column(
      children: <Widget>[
        if (e != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
                '${e.transactions} transactions · about ${e.kilobytes} KB',
                style: TextStyle(color: context.bm.textSecondary)),
          ),
        BmButton(
          label: 'Download $format',
          icon: Icons.download_rounded,
          onPressed: () => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
                content: Text('$format export prepared (preview only)'))),
        ),
      ],
    );
  }
}
