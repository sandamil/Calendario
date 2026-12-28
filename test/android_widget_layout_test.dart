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
}
