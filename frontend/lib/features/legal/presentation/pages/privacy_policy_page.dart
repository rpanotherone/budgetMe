import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_back_button.dart';
import 'package:spenticals/core/widgets/layout/bm_screen.dart';

const String supportEmail = 'support@spenticals.com';

/// Bump together with the hosted copy whenever the wording changes.
final DateTime privacyEffectiveDate = DateTime(2026, 12, 10);

const String privacyIntro =
    'Spenticals is a personal budgeting app. Every profile is either offline, with its data on your phone, or online, with its data saved to your account. The app has no ads, analytics or tracking.';

/// Keep the wording identical to docs/legal/privacy-policy.html and PRIVACY_POLICY.md (the hosted copy the stores link to).
const List<(String, String)> privacySections = <(String, String)>[
  (
    'Offline profiles',
    'The profile name you choose, your transactions, categories, budget plans, recurring items, loans, investments, rules, receipt photos and app settings are kept in the app\'s private storage on your phone. We do not receive it and cannot see it. No email address or account is needed.'
  ),
  (
    'Online profiles',
    'When you create an online profile, or move an offline one online, we store on our server: your email address (confirmed with a code we email you), your name, your password as a salted hash (never the password itself), and the data you enter: transactions, categories, budget plans, recurring items, loans and repayments (including the names you give them), investments, rules, receipt photos, shared expenses, groups and group membership. We use it only to run the app for you. Moving an offline profile online uploads its data once to your account; a copy stays on your phone for 30 days and is then deleted.'
  ),
  (
    'Emails we send',
    'The codes you ask for, to confirm your email address and to reset a password, and budget alerts if you switch them on for an online profile. They are sent through our email delivery provider.'
  ),
  (
    'Push notifications',
    'For online profiles, if you allow them: our server keeps your phone\'s notification address and sends alerts through Google Firebase Cloud Messaging (and Apple\'s service on an iPhone). An alert can name a budget or a shared expense and its amount, and may show on your lock screen. You can switch them off at any time.'
  ),
  (
    'Offline copy of an online profile',
    'So an online profile also opens without a connection, the app keeps what you last viewed, and changes waiting to be sent, in its private storage on your phone. It is removed when you remove the profile or delete the account.'
  ),
  (
    'Shared groups',
    'Online profiles can share a group. Members of a group see its entries, their receipt photos, the shared expenses and payments, and the names of the people in them. Group admins also see members\' email addresses.'
  ),
  (
    'Camera and photos',
    'The app opens the camera or your photo library only when you add a receipt, and keeps only the photo you take or choose. It does not read the text in it.'
  ),
  (
    'Security records',
    'To protect accounts, the server records security events (sign-in, password reset, group changes, account deletion) with your account id and IP address. These records contain no email address, password or budget data, and are deleted after 12 months.'
  ),
  (
    'PIN and biometrics',
    'Your PIN is stored as a salted hash on your phone. If you turn on biometric unlock, the PIN is also kept in your phone\'s secure keystore or Keychain and released only after your phone confirms your fingerprint or face. Spenticals never receives your fingerprint or face data. An online profile keeps its sign-in session in the same secure storage.'
  ),
  (
    'What we collect',
    'Offline profiles: nothing. Online profiles: only what is described above. We do not sell your data, and we do not share it with advertisers or analytics services.'
  ),
  (
    'Backups and sharing',
    'For offline profiles, a backup file is created only when you ask for one, and goes only where you choose to save or share it. Backup files and CSV exports are not encrypted: anyone who has the file can read it, so keep it somewhere safe. A CSV export of your transactions is made only when you ask, and goes only where you share it. Your phone\'s own backup service (for example iCloud) may include app data, under that provider\'s terms.'
  ),
  (
    'Keeping and deleting data',
    'Your data stays until you delete it. Offline: delete the profile under Backup & security, or uninstall the app. Online: open Account & security and choose Delete account. Your account and your data on the server are deleted. Entries you added to a group shared with other people stay with that group, shown as "Deleted user". If you are the only admin of a shared group, make someone else an admin or delete the group first. You can also ask us to delete your account by email. Backup files you saved elsewhere must be deleted by you.'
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
    'If we change what the app collects or sends, we will update this policy before that version is released.'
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
            Text(privacyIntro, style: text.body),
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
