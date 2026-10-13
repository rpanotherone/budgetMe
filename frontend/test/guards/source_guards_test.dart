import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Source-level guards for conventions that are easy to break by accident.
List<File> _dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

bool _isAuth(File f) => f.path.replaceAll('\\', '/').contains('/features/auth/');

void main() {
  test('no "Rs" currency text anywhere in lib (use formatInr / the rupee sign)',
      () {
    final offenders = <String>[];
    final rs = RegExp(r"""['"][^'"\n]*\bRs\.? ?\d""");
    for (final f in _dartFiles('lib')) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (rs.hasMatch(lines[i]) || lines[i].contains("'Rs ")) {
          offenders.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty);
  });

  test('no silent no-op handlers in pages or shared widgets', () {
    final offenders = <String>[];
    final noop = RegExp(r'on(Pressed|Tap|Changed)\s*:\s*(\(_?\)|\(\w*\))\s*\{\s*\}');
    for (final f in <File>[
      ..._dartFiles('lib/features').where((f) => !_isAuth(f)),
      ..._dartFiles('lib/core/widgets'),
    ]) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (noop.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'use showComingSoon / a real handler, or null to disable');
  });

  test('no hard-coded "May 2026" style dates or fixed years in UI strings', () {
    final offenders = <String>[];
    final year = RegExp(r"""['"][^'"\n]*\b20[2-3]\d\b[^'"\n]*['"]""");
    for (final f in _dartFiles('lib/features').where((f) => !_isAuth(f))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (year.hasMatch(lines[i]) &&
            !lines[i].contains('SGB Gold 2022') && // a bond's product name
            !lines[i].trimLeft().startsWith('//')) {
          offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
