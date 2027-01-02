@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Los widgets y sus filas evitan separadores View incompatibles con RemoteViews', () {
    final layouts = Directory('android/app/src/main/res/layout')
        .listSync()
        .whereType<File>()
        .where((file) => file.uri.pathSegments.last.startsWith('widget_'));
    expect(layouts, isNotEmpty);
    for (final file in layouts) {
      final xml = file.readAsStringSync();
      // En Android 10 incluso un View vacío impide inflar el widget completo.
      expect(
        xml,
        isNot(matches(RegExp(r'<(?:android\.view\.)?View[\s/>]'))),
        reason: file.path,
      );
    }
  });

  test('Cada color de los widgets existe en modo claro y oscuro', () {
    const root = 'android/app/src/main';
    final used = <String>{};
    for (final file in Directory(
      root,
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.kt') && !file.path.endsWith('.xml')) continue;
      used.addAll(
        RegExp(r'(?:R\.color\.|@color/)(widget_\w+)')
            .allMatches(file.readAsStringSync())
            .map((match) => match[1]!),
      );
    }
    expect(used, isNotEmpty);
    for (final theme in ['values', 'values-night']) {
      final colors = File('$root/res/$theme/widget_colors.xml')
          .readAsStringSync();
      for (final name in used) {
        expect(colors, contains('name="$name"'), reason: theme);
      }
    }
  });
}
