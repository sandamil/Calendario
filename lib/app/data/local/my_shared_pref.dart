import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../config/translations/localization_service.dart';

class MySharedPref {
  // prevent making instance
  MySharedPref._();

  // get storage
  static late SharedPreferences _sharedPreferences;

  static List<String> get gridStyle =>
      _sharedPreferences.getStringList('calendar.grid.style') ?? const [];
  static Future<void> setGridStyle(List<String> value) async {
    await _sharedPreferences.setStringList('calendar.grid.style', value);
  }

  // STORING KEYS
  static const String _currentLocalKey = 'current_local';
  static const String _cuadranteName = 'cuadranteName';
  static const String _lightThemeKey = 'is_theme_light';

  /// init get storage services
  static Future<void> init() async {
    _sharedPreferences = await SharedPreferences.getInstance();
  }

  static void setStorage(SharedPreferences sharedPreferences) {
    _sharedPreferences = sharedPreferences;
  }

  /// set theme current type as light theme
  static Future<void> setThemeIsLight(bool lightTheme) =>
      _sharedPreferences.setBool(_lightThemeKey, lightTheme);

  /// get if the current theme type is light
  static bool getThemeIsLight() =>
      _sharedPreferences.getBool(_lightThemeKey) ??
      false; // set the default theme (true for light, false for dark)

  /// save current locale
  static Future<void> setCurrentLanguage(String languageCode) =>
      _sharedPreferences.setString(_currentLocalKey, languageCode);

  /// get current locale
  static Locale getCurrentLocal() {
    String? langCode = _sharedPreferences.getString(_currentLocalKey);
    // default language is english
    if (langCode == null) {
      return LocalizationService.defaultLanguage;
    }
    return LocalizationService.supportedLanguages[langCode]!;
  }

  static Future<void> setCuadrantesList(List<String> list) async {
    await _sharedPreferences.setStringList(_cuadranteName, list);
  }

  static Future<void> deleteCuadrantesList() async {
    await _sharedPreferences.remove(_cuadranteName);
  }

  static List<String>? getStringList() {
    List<String>? cuadranteNamesList = _sharedPreferences.getStringList(
      _cuadranteName,
    );
    return cuadranteNamesList;
  }

  /// ________________________TUTORIAL____________________________
  static Future<void> setTutoHomeFirst(bool first) =>
      _sharedPreferences.setBool('tutoHomeFirst', first);

  static bool getTutoHomeFirst() {
    return _sharedPreferences.getBool("tutoHomeFirst") ?? true;
  }

  static Future<void> setTutoTaskFirst(bool first) =>
      _sharedPreferences.setBool('tutoTask', first);

  static bool getTutoTaskFirst() =>
      _sharedPreferences.getBool("tutoTask") ?? true;

  static Future<void> setTutoAddTaskFirst(bool first) =>
      _sharedPreferences.setBool('tutoAddTask', first);

  static bool getTutoAddTaskFirst() =>
      _sharedPreferences.getBool("tutoAddTask") ?? true;

  static Future<void> setTutoCuadranteFirst(bool first) =>
      _sharedPreferences.setBool('tutoCuadrante', first);

  static bool getTutoCuadranteFirst() =>
      _sharedPreferences.getBool("tutoCuadrante") ?? true;

  /// clear all data from shared pref
  static Future<void> clear() async => await _sharedPreferences.clear();
}
