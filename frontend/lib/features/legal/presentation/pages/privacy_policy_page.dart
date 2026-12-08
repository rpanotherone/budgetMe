import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_back_button.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';

const String supportEmail = 'support@spenticals.com';

/// Bump together with the hosted copy whenever the wording changes.
final DateTime privacyEffectiveDate = DateTime(2026, 12, 9);

/// Keep the wording identical to docs/legal/privacy-policy.html (the hosted copy the stores link to).
const List<(String, String)> privacySections = <(String, String)>[
  (
    'What the app stores on your device',
    'The profile name you choose, your transactions, categories, budget plans, groups and app settings. This is kept in the app\'s private storage on your phone. We do not receive it and cannot see it.'
  ),
  (
    'PIN and biometrics',
    'Your PIN is stored as a salted hash. If you turn on biometric unlock, the PIN is also kept in your phone\'s secure keystore or Keychain and released only after your phone confirms your fingerprint or face. Spenticals never receives your fingerprint or face data.'
  ),
  (
    'What we collect',
    'Nothing from the app. It does not send your data to us or to third parties.'
  ),
  (
    'Backups and sharing',
    'A backup file is created only when you ask for one, and goes only where you choose to save or share it. Backup files are not encrypted: anyone who has the file can read it, so keep it somewhere safe. Your phone\'s own backup service (for example iCloud) may include app data, under that provider\'s terms.'
  ),
  (
    'Keeping and deleting data',
    'Your data stays until you delete it. You can delete a profile in the app under Backup & security, or remove everything by uninstalling the app. Backup files you saved elsewhere must be deleted by you.'
  ),
  (
    'If you contact us',
    'If you email us, we receive your email address and what you write, and use it only to answer you.'
  ),
  (
    'Children',
    'Spenticals is not directed at children under 13.'
  ),
  (
    'Changes to this policy',
    'If the app starts collecting or sending data, for example with online accounts or sync, this policy will be updated before that version is released.'
  ),
  (
    'Contact',
    'Questions or requests: support@spenticals.com'
  ),
];

/// Readable offline and before any profile is unlocked.
class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = context.bmText;
    return BmScreen(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: BmBackButton(
                onPressed: () => context.canPop() ? context.pop() : context.go('/'),
              ),
            ),
            const SizedBox(height: 12),
            Semantics(header: true, child: Text('Privacy policy', style: text.pageTitle)),
            const SizedBox(height: 4),
            Text('Effective ${DateFormat('d MMMM y').format(privacyEffectiveDate)}', style: text.caption),
            const SizedBox(height: 12),
            Text('Spenticals is a personal budgeting app. In this version your data stays on your device: there is no online account, and the app has no ads, analytics or tracking.', style: text.body),
            for (final (heading, body) in privacySections) ...<Widget>[
              const SizedBox(height: 18),
              Semantics(header: true, child: Text(heading, style: text.label)),
              const SizedBox(height: 6),
              SelectableText(body, style: text.body),
            ],
          ],
        ),
      ),
    );
  }
}
