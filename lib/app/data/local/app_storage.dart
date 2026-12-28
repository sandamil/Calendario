import 'legacy_preferences_native.dart'
    if (dart.library.js_interop) 'legacy_preferences_web.dart';

import 'package:shared_preferences/shared_preferences.dart';

class AppStorage {
  static Future<void> write({
    required String key,
    required String value,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  static Future<String> read({required String key}) async {
    final prefs = await SharedPreferences.getInstance();

    if (prefs.containsKey(key)) {
      return prefs.getString(key) ?? '';
    }

    // Migrar el valor antiguo si existe en instalaciones anteriores.
    final oldValue = await readLegacyPreference(key);
    if (prefs.containsKey(key)) return prefs.getString(key) ?? '';
    if (oldValue is String) {
      // Mantener el original para que un fallo de escritura no destruya la copia anterior.
      await prefs.setString(key, oldValue);
      return oldValue;
    }

    return '';
  }
}
