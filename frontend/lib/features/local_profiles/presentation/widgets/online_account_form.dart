import 'dart:async';

import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/online/online_gateway.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _Step { email, code, password }

/// Signs a profile in to its server account: email, then the emailed code. An existing account is signed in by the
/// code; a new one also chooses a password. Used when creating an online profile, upgrading an offline one and
/// signing in again.
class OnlineAccountForm extends ConsumerStatefulWidget {
  const OnlineAccountForm({
    required this.profileId,
    required this.fullName,
    required this.onSignedIn,
    this.fixedEmail,
    super.key,
  });

  final String profileId;

  /// The name a new account is created with. Empty: the form asks for it.
  final String fullName;

  /// Set when the profile already belongs to an account.
  final String? fixedEmail;

  final Future<void> Function(UserProfile user) onSignedIn;

  @override
  ConsumerState<OnlineAccountForm> createState() => _OnlineAccountFormState();
}

class _OnlineAccountFormState extends ConsumerState<OnlineAccountForm> {
  late final TextEditingController _email = TextEditingController(text: widget.fixedEmail ?? '');
  final TextEditingController _fullName = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _password = TextEditingController();
  late final OnlineGateway _gateway = ref.read(onlineGatewayProvider)(widget.profileId);
  _Step _step = _Step.email;
  String? _proof;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _fullName.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  String get _address => _email.text.trim().toLowerCase();

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ProfileException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = apiErrorMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _send() => _run(() async {
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_address)) {
          throw const ProfileException('Enter a valid email address.');
        }
        final devCode = await _gateway.sendCode(_address);
        _code.text = devCode ?? '';
        _step = _Step.code;
      });

  Future<void> _verify() => _run(() async {
        if (_code.text.trim().length < 4) {
          throw const ProfileException('Enter the code from the email.');
        }
        final result = await _gateway.verifyCode(_address, _code.text.trim());
        if (result.user != null) {
          await widget.onSignedIn(result.user!);
        } else {
          _proof = result.verificationToken;
          _step = _Step.password;
        }
      });

  Future<void> _register() => _run(() async {
        final name = widget.fullName.isNotEmpty ? widget.fullName : _fullName.text.trim();
        if (name.isEmpty) throw const ProfileException('Enter your name.');
        if (_password.text.length < 8) {
          throw const ProfileException('The password needs at least 8 characters.');
        }
        final user = await _gateway.register(
          email: _address,
          password: _password.text,
          fullName: name,
          verificationToken: _proof!,
        );
        await widget.onSignedIn(user);
      });

  @override
  Widget build(BuildContext context) {
    final text = context.bmText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_step == _Step.email) ...<Widget>[
          BmTextField(
            label: 'Email address',
            hint: 'you@example.com',
            controller: _email,
            enabled: !_busy && widget.fixedEmail == null,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const <String>[AutofillHints.email],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => unawaited(_send()),
          ),
          const SizedBox(height: 8),
          Text('We email you a 6-digit code to confirm the address is yours.', style: text.caption),
        ],
        if (_step == _Step.code) ...<Widget>[
          Text('Enter the code sent to $_address.', style: text.body),
          const SizedBox(height: 12),
          BmTextField(
            label: 'Code from the email',
            hint: '123456',
            controller: _code,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            autofillHints: const <String>[AutofillHints.oneTimeCode],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => unawaited(_verify()),
          ),
        ],
        if (_step == _Step.password) ...<Widget>[
          Text('Email confirmed. Choose a password for your new account.', style: text.body),
          const SizedBox(height: 12),
          if (widget.fullName.isEmpty) ...<Widget>[
            BmTextField(
              label: 'Your name',
              hint: 'e.g. Asha',
              controller: _fullName,
              enabled: !_busy,
              autofillHints: const <String>[AutofillHints.name],
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
          ],
          BmTextField(
            label: 'Password (at least 8 characters)',
            hint: '••••••••',
            obscureText: true,
            controller: _password,
            enabled: !_busy,
            autofillHints: const <String>[AutofillHints.newPassword],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => unawaited(_register()),
          ),
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(_error!, style: text.body.copyWith(color: context.bm.dangerText)),
          ),
        ],
        const SizedBox(height: 16),
        BmButton(
          label: switch (_step) {
            _Step.email => 'Send code',
            _Step.code => 'Confirm code',
            _Step.password => 'Create account',
          },
          loading: _busy,
          onPressed: _busy
              ? null
              : () => unawaited(switch (_step) {
                    _Step.email => _send(),
                    _Step.code => _verify(),
                    _Step.password => _register(),
                  }),
        ),
        if (_step == _Step.code) ...<Widget>[
          const SizedBox(height: 8),
          BmButton(
            label: widget.fixedEmail == null ? 'Use another email or resend' : 'Send a new code',
            variant: BmButtonVariant.ghost,
            onPressed: _busy
                ? null
                : () => setState(() {
                      _step = _Step.email;
                      _error = null;
                    }),
          ),
        ],
      ],
    );
  }
}
