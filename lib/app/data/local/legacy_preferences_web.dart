import 'dart:convert';

import 'package:web/web.dart' as web;

/// GetStorage 2.x escribía un objeto JSON en localStorage. Solo lectura.
Future<Object?> readLegacyPreference(String key) async {
  final raw = web.window.localStorage.getItem('GetStorage');
  if (raw == null) return null;
  try {
    final values = jsonDecode(raw);
    return values is Map ? values[key] : null;
  } on FormatException {
    return null;
  }
}
