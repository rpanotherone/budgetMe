/// Production UI bugs found by the UI test pass (details, repro and severity: docs/UI_TEST_REPORT.md).
/// A test whose key is listed here is SKIPPED (never weakened) and its name carries the bug id; delete the entry
/// when the bug is fixed and the test runs again.
const Map<String, String> knownBugs = <String, String>{
  'name:/otp': 'FE-063',
  'deadend:/notifications': 'FE-061',
  'seeall:/home': 'FE-018',
  'target:/sync-status': 'FE-062',
  'target:/categories': 'FE-062',
  'deadend:/investments': 'DEFERRED-pending-build',
  'deadend:/loans': 'DEFERRED-pending-build',
  'deadend:/groups': 'DEFERRED-pending-build',
  'deadend:/categories': 'DEFERRED-pending-build',
  'deadend:/reports': 'DEFERRED-pending-build',
  'deadend:/export': 'DEFERRED-pending-build',
  'deadend:/icon-manager': 'DEFERRED-pending-build',
  'scale:/investments@360x2.0': 'DEFERRED-pending-build',
  'scale:/investments@390x2.0': 'DEFERRED-pending-build',

};

bool skipFor(String key) => knownBugs.containsKey(key);

/// Suffix for the test name: the bug id when the case is a known bug.
String bugTag(String key) =>
    knownBugs.containsKey(key) ? ' [SKIPPED - ${knownBugs[key]}]' : '';

/// Bug catalogue (id -> one line). Full write-up: docs/UI_TEST_REPORT.md; tracker rows: BUG_TRACKER.md section B.
const Map<String, String> bugTitles = <String, String>{
  'name:/otp': 'FE-063',
  'FE-013': 'Transactions + button does nothing (existing)',
  'FE-018': 'Dead controls: See all, Continue to Review, Save Expense, ... (existing)',
  'FE-040': 'Onboarding overflows horizontally on narrow screens / landscape',
  'FE-041': 'Sync status and Notifications overflow on phones <= 430 px',
  'FE-042': 'Dead-end screens: no back/home control (incl. OTP, Groups without nav); feature pages have no inbound link',
  'FE-043': 'Profile overflows in landscape',
  'FE-044': 'Overflow at 1.3x system text scale',
  'FE-045': 'Overflow / clipped primary actions at 2.0x system text scale',
  'FE-046': 'Bottom-nav touch targets below 44 px',
  'FE-047': 'Tappable controls without an accessible name',
  'FE-048': 'No client-side email validation',
  'FE-049': 'textTertiary contrast below 4.5:1',
  'FE-050': 'Brand purple on dark surface contrast below 3:1 / 4.5:1',
  'FE-051': 'Text-field border contrast below 3:1',
};
