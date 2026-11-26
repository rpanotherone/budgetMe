import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExportPage extends ConsumerWidget {
  const ExportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final first = DateTime(now.year, now.month);
    final last = DateTime(now.year, now.month + 1, 0);
    return MasterPageShell(
      title: 'Export transactions',
      children: <Widget>[
        const MasterSectionLabel('Format'),
        Row(
          children: <Widget>[
            Expanded(
                child: _FormatCard(
                    icon: Icons.table_chart_rounded,
                    title: 'CSV',
                    subtitle: 'Excel compatible',
                    color: context.bm.success,
                    selected: true)),
            SizedBox(width: 10),
            Expanded(
                child: _FormatCard(
                    icon: Icons.picture_as_pdf_rounded,
                    title: 'PDF Report',
                    subtitle: 'Print ready',
                    color: context.bm.danger)),
          ],
        ),
        const MasterSectionLabel('What to include'),
        const _OptionsCard(),
        const MasterSectionLabel('Date range'),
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
        const BmComingSoonButton(label: 'Generate Export'),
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
      this.selected = false});

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return ComingSoonTap(
      label: '$title format',
      child: SizedBox(width: double.infinity, child: _card(context)),
    );
  }

  Widget _card(BuildContext context) {
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(title,
              style: TextStyle(
                  color: context.bm.textPrimary, fontWeight: FontWeight.w900)),
          Text(subtitle,
              style: TextStyle(color: context.bm.textTertiary, fontSize: 11)),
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
          _OptionRow(text: 'All transactions', enabled: true),
          _OptionRow(text: 'Budget vs actual summary', enabled: true),
          _OptionRow(text: 'Investment portfolio', enabled: false),
          _OptionRow(text: 'AI insights & trends', enabled: false),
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
