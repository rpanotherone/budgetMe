import 'dart:async';

import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/online/online_gateway.dart';
import 'package:spenticals/core/online/profile_export.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_back_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:spenticals/features/local_profiles/presentation/widgets/online_account_form.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Upgrades the open offline profile: PIN, account (verified email), confirm what is uploaded, upload.
class GoOnlinePage extends ConsumerStatefulWidget {
  const GoOnlinePage({super.key});

  @override
  ConsumerState<GoOnlinePage> createState() => _GoOnlinePageState();
}

class _GoOnlinePageState extends ConsumerState<GoOnlinePage> {
  final TextEditingController _pin = TextEditingController();
  String? _profileId;
  String _name = '';
  OnlineGateway? _gateway;
  bool _pinOk = false;
  UserProfile? _user;
  ExportCounts? _counts;
  String? _error;
  bool _busy = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    // Read once: the offline session ends when the upload succeeds, and dispose cannot read providers.
    final identity = ref.read(activeLocalSessionProvider)?.identity;
    if (identity != null) {
      _profileId = identity.userId;
      _name = identity.userName;
      _gateway = ref.read(onlineGatewayProvider)(identity.userId);
    }
  }

  @override
  void dispose() {
    _pin.dispose();
    // Left half way: this profile stays offline, so it must not stay signed in.
    if (!_done && _user != null) unawaited(_gateway!.signOut());
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on PinLockedException catch (e) {
      _error = e.toString();
    } on ProfileException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = apiErrorMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _checkPin() => _run(() async {
        await ref.read(localAuthControllerProvider).confirmPin(_pin.text);
        _pinOk = true;
      });

  Future<void> _upload() => _run(() async {
        await ref.read(localAuthControllerProvider).upgradeToOnline(_user!);
        _done = true;
        if (!mounted) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Your profile is now online.')));
        context.go('/home');
      });

  @override
  Widget build(BuildContext context) {
    final text = context.bmText;
    return BmScreen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(children: <Widget>[
            BmBackButton(onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/profile');
              }
            }),
            Text('Go online', style: text.pageTitle),
          ]),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 8),
                  if (_profileId == null)
                    Text('This profile is already online.', style: text.body)
                  else if (!_pinOk)
                    ..._pinStep(context)
                  else if (_user == null)
                    OnlineAccountForm(
                      profileId: _profileId!,
                      fullName: _name,
                      onSignedIn: (user) async {
                        final counts = await ref.read(localAuthControllerProvider).exportCounts();
                        if (mounted) {
                          setState(() {
                            _user = user;
                            _counts = counts;
                          });
                        }
                      },
                    )
                  else
                    ..._confirmStep(context),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(_error!, style: text.body.copyWith(color: context.bm.dangerText)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _pinStep(BuildContext context) => <Widget>[
        Text(
          'Your budgets, categories and entries move to an online account. After that this profile needs the '
          'internet, and you can use the same data on another phone. This cannot be switched back.',
          style: context.bmText.body,
        ),
        const SizedBox(height: 16),
        BmTextField(
          label: 'PIN',
          hint: '••••',
          obscureText: true,
          controller: _pin,
          enabled: !_busy,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => unawaited(_checkPin()),
        ),
        const SizedBox(height: 16),
        BmButton(
          label: 'Continue',
          loading: _busy,
          onPressed: _busy ? null : () => unawaited(_checkPin()),
        ),
      ];

  List<Widget> _confirmStep(BuildContext context) {
    final c = _counts!;
    return <Widget>[
      Text('Upload to ${_user!.email}?', style: context.bmText.sectionTitle),
      const SizedBox(height: 8),
      Text(
        '${c.transactions} transactions, ${c.plans} budget plans and ${c.categories} categories of your own.',
        style: context.bmText.body,
      ),
      const SizedBox(height: 8),
      Text(
        'If the account already has data, your entries are added to it. Where both have a budget for the same '
        'month, the account\'s budget is kept. A copy stays on this phone for 30 days.',
        style: context.bmText.caption,
      ),
      const SizedBox(height: 16),
      BmButton(
        label: 'Upload and go online',
        loading: _busy,
        onPressed: _busy ? null : () => unawaited(_upload()),
      ),
    ];
  }
}
