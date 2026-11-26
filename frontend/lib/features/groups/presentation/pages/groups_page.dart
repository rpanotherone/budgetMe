import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class GroupsPage extends StatelessWidget {
  const GroupsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: 'Groups',
      trailing: BmIconAction(
        icon: Icons.add_rounded,
        tooltip: 'Create group',
        onPressed: comingSoon(context, 'Create group'),
      ),
      children: const <Widget>[
        MasterSectionLabel('My groups'),
        _GroupCards(),
        MasterSectionLabel('Singh family members'),
        _MemberList(),
        MasterSectionLabel('Split expense'),
        _SplitExpenseCard(),
      ],
    );
  }
}

class _GroupCards extends StatelessWidget {
  const _GroupCards();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        _GroupCard(
          icon: Icons.home_rounded,
          color: context.bm.brand,
          title: 'Singh Family',
          subtitle: '4 members | Personal',
          role: 'Admin',
          plans: '3 plans',
          selected: true,
        ),
        SizedBox(height: 8),
        _GroupCard(
          icon: Icons.business_rounded,
          color: context.bm.success,
          title: 'Acme Expenses',
          subtitle: '8 members | Business',
          role: 'Editor',
          plans: '1 plan',
        ),
      ],
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.role,
    required this.plans,
    this.selected = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final String role;
  final String plans;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return ComingSoonTap(
      label: 'Open $title',
      child: SizedBox(
        width: double.infinity,
        child: _card(context),
      ),
    );
  }

  Widget _card(BuildContext context) {
    return BmCard(
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 22,
            backgroundColor: color.withValues(alpha: selected ? 1 : 0.18),
            child: Icon(
              icon,
              color: selected || context.bm.surface.computeLuminance() < 0.5
                  ? context.bm.onBrand
                  : context.bm.glyphOn(color),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title,
                    style: TextStyle(
                        color: context.bm.textPrimary,
                        fontWeight: FontWeight.w900)),
                Text(subtitle, style: context.bmText.caption),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              BmPill(
                  label: role,
                  color: selected ? context.bm.accent : context.bm.success),
              const SizedBox(height: 4),
              Text(plans, style: context.bmText.caption),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemberList extends StatelessWidget {
  const _MemberList();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: <Widget>[
          _MemberRow(
              initials: 'RS',
              color: context.bm.brand,
              name: 'Rahul Sharma',
              subtitle: 'You',
              role: 'Admin'),
          _MemberRow(
              initials: 'PS',
              color: context.bm.success,
              name: 'Priya Sharma',
              subtitle: 'Joined 3 days ago',
              role: 'Editor'),
          _MemberRow(
              initials: 'AK',
              color: context.bm.amber,
              name: 'Amit Kumar',
              subtitle: 'Joined 1 week ago',
              role: 'Viewer'),
          Divider(color: context.bm.border),
          ComingSoonTap(
            label: 'Invite member',
            child: Row(
              children: <Widget>[
                CircleAvatar(
                    radius: 15,
                    backgroundColor: context.bm.field,
                    child: Icon(Icons.add_rounded,
                        color: context.bm.accent, size: 16)),
                SizedBox(width: 10),
                Expanded(
                    child: Text('Invite member',
                        style: TextStyle(
                            color: context.bm.accentText,
                            fontWeight: FontWeight.w800))),
                Icon(Icons.chevron_right_rounded,
                    color: context.bm.textTertiary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.initials,
    required this.color,
    required this.name,
    required this.subtitle,
    required this.role,
  });

  final String initials;
  final Color color;
  final String name;
  final String subtitle;
  final String role;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          // R3-4: tinted avatar with the legible glyph tone (white/primary on a solid fill failed 4.5:1).
          CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.18),
              child: Text(initials,
                  style: TextStyle(
                      color: context.bm.textPrimary,
                      fontWeight: FontWeight.w900))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(name,
                      style: TextStyle(
                          color: context.bm.textPrimary,
                          fontWeight: FontWeight.w800)),
                  Text(subtitle, style: context.bmText.caption),
                ]),
          ),
          BmPill(label: role, color: color),
        ],
      ),
    );
  }
}

class _SplitExpenseCard extends StatelessWidget {
  const _SplitExpenseCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Goa Trip - ₹18,000', style: context.bmText.sectionTitle),
          SizedBox(height: 10),
          _SplitRow(
              name: 'Rahul paid ₹18,000',
              status: 'Paid',
              color: context.bm.success),
          _SplitRow(
              name: 'Priya owes ₹6,000',
              status: 'Pending',
              color: context.bm.amber),
          _SplitRow(
              name: 'Amit owes ₹6,000',
              status: 'Pending',
              color: context.bm.amber),
          SizedBox(height: 10),
          BmButton(
              label: 'Split an expense',
              icon: Icons.call_split_rounded,
              onPressed: () => context.push('/group-split')),
          SizedBox(height: 10),
          BmComingSoonButton(
              label: 'Send reminders', variant: BmButtonVariant.secondary),
        ],
      ),
    );
  }
}

class _SplitRow extends StatelessWidget {
  const _SplitRow({
    required this.name,
    required this.status,
    required this.color,
  });

  final String name;
  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Expanded(
              child: Text(name,
                  style: context.bmText.body.copyWith(
                      color: context.bm.textPrimary,
                      fontWeight: FontWeight.w600))),
          BmPill(label: status, color: color),
        ],
      ),
    );
  }
}
