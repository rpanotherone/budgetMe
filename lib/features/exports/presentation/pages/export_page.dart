import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';

class ExportPage extends StatelessWidget {
  const ExportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: 'Export & Share',
      children: const <Widget>[
        MasterSectionLabel('Format'),
        Row(
          children: <Widget>[
            Expanded(
                child: _FormatCard(
                    icon: Icons.table_chart_rounded,
                    title: 'CSV',
                    subtitle: 'Excel compatible',
                    color: AppColors.success,
                    selected: true)),
            SizedBox(width: 10),
            Expanded(
                child: _FormatCard(
                    icon: Icons.picture_as_pdf_rounded,
                    title: 'PDF Report',
                    subtitle: 'Print ready',
                    color: AppColors.danger)),
          ],
        ),
        MasterSectionLabel('What to include'),
        _OptionsCard(),
        MasterSectionLabel('Date range'),
        Row(
          children: <Widget>[
            Expanded(child: _DateBox(label: 'From', value: '1 May 2026')),
            SizedBox(width: 10),
            Expanded(child: _DateBox(label: 'To', value: '31 May 2026')),
          ],
        ),
        MasterSectionLabel('Share via'),
        _ShareGrid(),
        SizedBox(height: 16),
        BmButton(label: 'Generate Export'),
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
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(title,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w900)),
          Text(subtitle,
              style:
                  const TextStyle(color: AppColors.textTertiary, fontSize: 11)),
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

class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.text, required this.enabled});

  final String text;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(enabled ? Icons.check_rounded : Icons.close_rounded,
            color: enabled ? AppColors.success : AppColors.textTertiary),
        const SizedBox(width: 10),
        Expanded(
            child: Text(text,
                style: TextStyle(
                    color: enabled ? Colors.white : AppColors.textSecondary))),
        Switch(value: enabled, onChanged: (_) {}),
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
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label,
              style:
                  const TextStyle(color: AppColors.textTertiary, fontSize: 11)),
          const SizedBox(height: 6),
          Row(children: <Widget>[
            const Icon(Icons.calendar_month_rounded,
                color: AppColors.textSecondary, size: 18),
            const SizedBox(width: 6),
            Expanded(
                child: Text(value,
                    style: const TextStyle(color: Colors.white, fontSize: 12)))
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
    return const Row(
      children: <Widget>[
        Expanded(
            child: _ShareItem(
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                color: AppColors.success)),
        SizedBox(width: 8),
        Expanded(
            child: _ShareItem(
                icon: Icons.mail_rounded,
                label: 'Email',
                color: AppColors.textSecondary)),
        SizedBox(width: 8),
        Expanded(
            child: _ShareItem(
                icon: Icons.download_rounded,
                label: 'Download',
                color: AppColors.textSecondary)),
        SizedBox(width: 8),
        Expanded(
            child: _ShareItem(
                icon: Icons.link_rounded,
                label: 'Copy link',
                color: AppColors.textSecondary)),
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
