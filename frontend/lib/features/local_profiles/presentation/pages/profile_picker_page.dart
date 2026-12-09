import 'package:go_router/go_router.dart';
import 'dart:async';

import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/online/online_gateway.dart';
import 'package:spenticals/features/local_profiles/presentation/widgets/online_account_form.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/brand/bm_logo.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// The entry of the phone app: choose a profile and enter its PIN, or create one (offline or online). On success the
/// active session is set and the router moves on to Home.
class ProfilePickerPage extends ConsumerStatefulWidget {
  const ProfilePickerPage({super.key});

  @override
  ConsumerState<ProfilePickerPage> createState() => _ProfilePickerPageState();
}

class _ProfilePickerPageState extends ConsumerState<ProfilePickerPage> {
  LocalProfile? _selected;
  bool _creating = false;
  final TextEditingController _name = TextEditingController();
  final TextEditingController _pin = TextEditingController();
  final TextEditingController _pin2 = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _bioAvailable = false;

  /// Chosen type of the profile being created; null until the person picks one.
  bool? _online;

  /// Set while an online profile is being signed in: the id of the new profile, or of the one signing in again.
  String? _accountFor;

  @override
  void dispose() {
    _name.dispose();
    _pin.dispose();
    _pin2.dispose();
    super.dispose();
  }

  void _reset({LocalProfile? selected, bool creating = false}) {
    setState(() {
      _selected = selected;
      _creating = creating;
      _error = null;
      _bioAvailable = false;
      _busy = false;
      _online = null;
      _accountFor = null;
      _name.clear();
      _pin.clear();
      _pin2.clear();
    });
    if (selected != null) unawaited(_prepareBiometric(selected));
  }

  /// Offers biometric unlock for the chosen profile when it was turned on and the device supports it: the prompt is
  /// shown once automatically, and the button stays for another try. The PIN field is always there as the fallback.
  Future<void> _prepareBiometric(LocalProfile profile) async {
    final enabled =
        await ref.read(localAuthControllerProvider).biometricEnabledFor(profile.id);
    if (!mounted || _selected?.id != profile.id || !enabled) return;
    setState(() => _bioAvailable = true);
    await _unlockWithBiometric();
  }

  Future<void> _unlockWithBiometric() async {
    final profile = _selected;
    if (profile == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok =
          await ref.read(localAuthControllerProvider).unlockWithBiometric(profile);
      // On success the router leaves this page; on cancel/failure the PIN field takes over.
      if (!ok && mounted) setState(() => _busy = false);
    } on PinLockedException catch (e) {
      _setError(e.toString());
    } on SignInRequiredException {
      _askToSignInAgain();
    } on ProfileException catch (e) {
      _setError(e.message);
      // A connection problem leaves biometric unlock usable; a rejected stored PIN does not.
      if (mounted && e.message.startsWith('Biometric')) setState(() => _bioAvailable = false);
    } catch (_) {
      _setError('Could not open this profile on this device.');
    }
  }

  Future<void> _submit() async {
    final auth = ref.read(localAuthControllerProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_creating || _selected == null) {
        if (_online == null) {
          throw const _ChoiceMissing();
        }
        if (_pin.text != _pin2.text) {
          throw const ProfileException('The two PINs do not match');
        }
        if (_online!) {
          await auth.validateNew(_name.text, _pin.text);
          if (mounted) {
            setState(() {
              _busy = false;
              _accountFor = const Uuid().v4();
            });
          }
          return;
        }
        await auth.createAndUnlock(_name.text, _pin.text);
      } else {
        await auth.unlock(_selected!, _pin.text);
      }
      // The router reacts to the active session and leaves this page.
    } on PinLockedException catch (e) {
      _setError(e.toString());
    } on SignInRequiredException {
      _askToSignInAgain();
    } on _ChoiceMissing {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Choose Offline or Online.';
        });
      }
    } on ProfileException catch (e) {
      _setError(e.message);
    } catch (_) {
      _setError('Could not open this profile on this device.');
    }
  }

  void _askToSignInAgain() {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = null;
      _accountFor = _selected!.id;
    });
  }

  void _setError(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
      _pin.clear();
      _pin2.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(localProfilesProvider);
    final text = context.bmText;
    return BmScreen(
      gradient: true,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 24),
            const Center(child: BmLogoMark(size: 64)),
            const SizedBox(height: 12),
            Text('Spenticals', textAlign: TextAlign.center, style: text.title),
            const SizedBox(height: 4),
            Text('Budget on this phone, or with an online account.',
                textAlign: TextAlign.center, style: text.body),
            const SizedBox(height: 24),
            profiles.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text(
                'Could not open the profile list on this device.',
                style: text.body,
              ),
              data: (list) => _content(context, list),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, List<LocalProfile> list) {
    final text = context.bmText;
    if (_accountFor != null) return _account(context);
    if (_creating || (list.isEmpty && _selected == null)) {
      return _form(context, creating: true, canCancel: list.isNotEmpty);
    }
    if (_selected != null) {
      return _form(context, creating: false, canCancel: true);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Who is using Spenticals?', style: text.sectionTitle),
        const SizedBox(height: 12),
        for (final p in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              button: true,
              label: 'Open profile ${p.displayName}${p.online ? ', online' : ''}',
              child: InkWell(
                onTap: () => _reset(selected: p),
                child: BmCard(
                  child: Row(
                    children: <Widget>[
                      CircleAvatar(
                          child: Text(p.displayName.characters.first.toUpperCase())),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(p.displayName, style: text.body),
                            Text(p.online ? 'Online · ${p.email ?? ''}' : 'Offline · this phone',
                                style: text.caption),
                          ],
                        ),
                      ),
                      const Icon(Icons.lock_outline_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        BmButton(
          label: 'Add profile',
          icon: Icons.person_add_alt_1_rounded,
          variant: BmButtonVariant.secondary,
          onPressed: () => _reset(creating: true),
        ),
      ],
    );
  }

  /// The account step of a new online profile, or of one whose server session ended.
  Widget _account(BuildContext context) {
    final text = context.bmText;
    final again = _selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(again == null ? 'Your online account' : 'Sign in again', style: text.sectionTitle),
        const SizedBox(height: 12),
        OnlineAccountForm(
          key: ValueKey<String>(_accountFor!),
          profileId: _accountFor!,
          fullName: again?.displayName ?? _name.text.trim(),
          fixedEmail: again?.email,
          onSignedIn: (user) async {
            final auth = ref.read(localAuthControllerProvider);
            if (again != null) {
              auth.openOnline(again.id, user);
              return;
            }
            await auth.createOnline(
                profileId: _accountFor!, name: _name.text, pin: _pin.text, user: user);
          },
        ),
        const SizedBox(height: 8),
        BmButton(label: 'Back', variant: BmButtonVariant.ghost, onPressed: () => _reset()),
        TextButton(
          onPressed: () => context.push('/privacy'),
          child: const Text('Privacy policy'),
        ),
      ],
    );
  }

  Widget _typeChoice(BuildContext context,
      {required bool online, required IconData icon, required String title, required String detail}) {
    final text = context.bmText;
    final selected = _online == online;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: _busy
              ? null
              : () => setState(() {
                    _online = online;
                    _error = null;
                  }),
          child: BmCard(
            child: Row(
              children: <Widget>[
                Icon(icon, color: selected ? context.bm.accent : context.bm.textSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: text.body),
                      Text(detail, style: text.caption),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: selected ? context.bm.accent : context.bm.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(BuildContext context,
      {required bool creating, required bool canCancel}) {
    final text = context.bmText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
            creating
                ? 'Create a profile'
                : 'Welcome back, ${_selected!.displayName}',
            style: text.sectionTitle),
        const SizedBox(height: 12),
        if (creating) ...<Widget>[
          BmTextField(
            label: 'Your name',
            hint: 'e.g. Asha',
            controller: _name,
            enabled: !_busy,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          _typeChoice(context,
              online: false,
              icon: Icons.phone_android_rounded,
              title: 'Offline',
              detail: 'Data stays on this phone. No email, works without internet.'),
          _typeChoice(context,
              online: true,
              icon: Icons.cloud_outlined,
              title: 'Online',
              detail: 'Saved to your account, verified by email. Needs internet. Shared groups.'),
          const SizedBox(height: 2),
        ],
        BmTextField(
          label: creating ? 'Choose a PIN (4 to 64 characters)' : 'PIN',
          hint: '••••',
          obscureText: true,
          controller: _pin,
          enabled: !_busy,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: creating ? TextInputAction.next : TextInputAction.done,
          onSubmitted: creating ? null : (_) => unawaited(_submit()),
        ),
        if (creating) ...<Widget>[
          const SizedBox(height: 12),
          BmTextField(
            label: 'Repeat the PIN',
            hint: '••••',
            obscureText: true,
            controller: _pin2,
            enabled: !_busy,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => unawaited(_submit()),
          ),
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(_error!,
                style: text.body.copyWith(color: context.bm.dangerText)),
          ),
        ],
        const SizedBox(height: 16),
        BmButton(
          label: !creating ? 'Unlock' : (_online ?? false) ? 'Continue' : 'Create profile',
          loading: _busy,
          onPressed: _busy ? null : () => unawaited(_submit()),
        ),
        if (!creating && _bioAvailable) ...<Widget>[
          const SizedBox(height: 8),
          BmButton(
            label: 'Use biometrics',
            icon: Icons.fingerprint_rounded,
            variant: BmButtonVariant.secondary,
            onPressed: _busy ? null : () => unawaited(_unlockWithBiometric()),
          ),
        ],
        if (canCancel) ...<Widget>[
          const SizedBox(height: 8),
          BmButton(
            label: 'Back',
            variant: BmButtonVariant.ghost,
            onPressed: _busy ? null : () => _reset(),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'The PIN guards the app on this device. Keep it safe: it cannot be recovered.',
          textAlign: TextAlign.center,
          style: text.caption,
        ),
        TextButton(
          onPressed: () => context.push('/privacy'),
          child: const Text('Privacy policy'),
        ),
      ],
    );
  }
}

class _ChoiceMissing implements Exception {
  const _ChoiceMissing();
}
