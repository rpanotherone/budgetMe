import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/validation/validators.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/feedback/bm_error_banner.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Create a FAMILY or BUSINESS group. The name rules mirror the backend (1-100 characters, no control characters).
class CreateGroupPage extends ConsumerStatefulWidget {
  const CreateGroupPage({super.key});

  @override
  ConsumerState<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends ConsumerState<CreateGroupPage> {
  final TextEditingController _name = TextEditingController();
  int _typeIndex = 0;
  bool _touched = false;
  bool _saving = false;
  String? _formError;

  GroupType get _type => GroupType.creatable[_typeIndex];
  String? get _nameError => _touched ? validateGroupName(_name.text) : null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _touched = true);
    if (validateGroupName(_name.text) != null) return;
    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      final group = await ref
          .read(groupsRepositoryProvider)
          .create(name: _name.text.trim(), type: _type);
      ref.invalidate(groupsListProvider);
      if (!mounted) return;
      showGroupSnack(context, '${group.name} created.');
      // The new group opens on its detail, where the admin sees the invite code.
      context.pushReplacement('/groups/${group.id}');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError =
            error is GroupFailure ? error.message : apiErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'New group', showBack: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                BmTextField(
                  controller: _name,
                  label: 'Group name',
                  hint: 'e.g. Sharma family',
                  icon: Icons.group_rounded,
                  enabled: !_saving,
                  textInputAction: TextInputAction.done,
                  errorText: _nameError,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 18),
                Text('Group type', style: context.bmText.label),
                const SizedBox(height: 6),
                for (var i = 0;
                    i < GroupType.creatable.length;
                    i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  _TypeOption(
                    type: GroupType.creatable[i],
                    selected: i == _typeIndex,
                    onTap:
                        _saving ? null : () => setState(() => _typeIndex = i),
                  ),
                ],
                if (_formError != null) ...<Widget>[
                  const SizedBox(height: 14),
                  BmErrorBanner(message: _formError!),
                ],
                const SizedBox(height: 22),
                BmButton(
                  label: _saving ? 'Creating...' : 'Create group',
                  loading: _saving,
                  onPressed: _saving ? null : _submit,
                ),
                const SizedBox(height: 8),
                Text(
                  'You become the admin and get an invite code to share.',
                  textAlign: TextAlign.center,
                  style: context.bmText.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One selectable group type (radio card, 48 px minimum height).
class _TypeOption extends StatelessWidget {
  const _TypeOption({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final GroupType type;
  final bool selected;
  final VoidCallback? onTap;

  String get _description => type == GroupType.family
      ? 'For your household or friends. Members see only this group\'s budget and expenses.'
      : 'For a team or small business. Members see only this group\'s budget and expenses.';

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: BmTap(
        label: '${type.label}. $_description',
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: double.infinity,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bm.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? bm.brand : bm.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? bm.accentText : bm.textTertiary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(type.label,
                          style: TextStyle(
                              color: bm.textPrimary,
                              fontWeight: FontWeight.w800)),
                      Text(_description, style: context.bmText.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
