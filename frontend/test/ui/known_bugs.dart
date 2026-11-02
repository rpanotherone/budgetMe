/// Production UI bugs / deferred pages still open after the final pass (details, repro and severity:
/// docs/UI_TEST_REPORT.md, docs/UI_DESIGN_CONFORMANCE.md, BUG_TRACKER.md section B). A test whose key is listed here is
/// SKIPPED (never weakened) and its name carries the bug id; delete the entry when the bug is fixed.
const Map<String, String> knownBugs = <String, String>{
  'name:/otp': 'FE-077',
  'deadend:/investments': 'DEFERRED-pending-build',
  'deadend:/loans': 'DEFERRED-pending-build',
  'deadend:/groups': 'DEFERRED-pending-build',
  'deadend:/categories': 'FE-080',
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
