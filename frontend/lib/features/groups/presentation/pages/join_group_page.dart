import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/feedback/bm_error_banner.dart';
import 'package:spenticals/core/widgets/feedback/bm_rate_limit.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Join a group by invite code. The server counts every attempt (15 minute window), so a blank code is caught
/// here and a 429 turns into a countdown instead of letting the user keep tapping.
class JoinGroupPage extends ConsumerStatefulWidget {
  const JoinGroupPage({this.initialCode, super.key});

  /// Prefilled from a `?code=` deep link.
  final String? initialCode;

  @override
  ConsumerState<JoinGroupPage> createState() => _JoinGroupPageState();
}

class _JoinGroupPageState extends ConsumerState<JoinGroupPage> {
  late final TextEditingController _code =
      TextEditingController(text: _clean(widget.initialCode ?? ''));
  bool _joining = false;
  String? _fieldError;
  String? _formError;
  String? _lockMessage;
  late final CooldownTimer _lock = CooldownTimer(
    onTick: () {
      if (mounted) setState(() {});
    },
    onDone: () {
      if (!mounted) return;
      setState(() => _lockMessage = null);
      announcePolite(context, 'You can try joining again');
    },
  );

  static String _clean(String s) =>
      s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  @override
  void dispose() {
    _lock.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _clean(_code.text);
    if (code.isEmpty) {
      setState(() => _fieldError = 'Enter the invite code.');
      return;
    }
    setState(() {
      _joining = true;
      _fieldError = null;
      _formError = null;
    });
    try {
      final result = await ref.read(groupsRepositoryProvider).join(code);
      ref.invalidate(groupsListProvider);
      if (!mounted) return;
      showGroupSnack(
        context,
        result.alreadyMember
            ? 'You are already a member of ${result.group.name}.'
            : 'You joined ${result.group.name}.',
      );
      context.pushReplacement('/groups/${result.group.id}');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        if (error is GroupRateLimitedFailure) {
          // A throttle, not a failure: amber banner and a disabled countdown button.
          _lockMessage = error.message;
          _lock.start((error.retryAfterSeconds ?? 900).clamp(1, 3600));
        } else if (error is GroupNotFoundFailure) {
          _fieldError = 'This code is not valid or is no longer active. '
              'Check it, or ask the group admin for a new one.';
        } else {
          _formError =
              error is GroupFailure ? error.message : apiErrorMessage(error);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Join a group', showBack: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Text(
                  'Ask the group admin for the invite code. You join as a '
                  'Viewer; the admin can change your role later.',
                  style: context.bmText.body,
                ),
                const SizedBox(height: 16),
                BmTextField(
                  controller: _code,
                  label: 'Invite code',
                  hint: 'e.g. K7M2QX9WH4TB',
                  icon: Icons.vpn_key_rounded,
                  enabled: !_joining,
                  textInputAction: TextInputAction.done,
                  errorText: _fieldError,
                  inputFormatters: <TextInputFormatter>[
                    LengthLimitingTextInputFormatter(24),
                    TextInputFormatter.withFunction((old, value) =>
                        value.copyWith(text: value.text.toUpperCase())),
                  ],
                  onChanged: (_) {
                    if (_fieldError != null) {
                      setState(() => _fieldError = null);
                    }
                  },
                  onSubmitted: (_) {
                    if (!_lock.active && !_joining) _join();
                  },
                ),
                if (_formError != null) ...<Widget>[
                  const SizedBox(height: 14),
                  BmErrorBanner(message: _formError!),
                ],
                if (_lockMessage != null) ...<Widget>[
                  const SizedBox(height: 14),
                  BmWarningBanner(
                    message: 'Too many attempts to join a group.',
                    body: 'Try again in ${spokenWait(_lock.remaining)}.',
                  ),
                ],
                const SizedBox(height: 18),
                if (_lock.active)
                  BmCountdownButton(
                    remaining: _lock.remaining,
                    semanticsAction: 'Join group',
                    spokenStep: 60,
                  )
                else
                  BmButton(
                    label: _joining ? 'Joining...' : 'Join group',
                    loading: _joining,
                    onPressed: _joining ? null : _join,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
