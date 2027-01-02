// ignore_for_file: unused_import, unnecessary_import, unnecessary_const

import 'package:calendario2/config/util/hex_color.dart';
import 'package:material_ui/material_ui.dart';
import 'calendar_surfaces.dart';
import 'package:cupertino_ui/cupertino_ui.dart';

// TODO add your dark theme colors palette
class DarkThemeColors {
  //dark swatch
  static const Color primaryColor = Color(0xFFFF9800);
  static const Color primaryColor50 = const Color(0x80FFA500);
  static const Color accentColor = Color(0xFFFF9800);

  //APPBAR
  static const Color appBarColor = CalendarSurfaces.darkBackground;

  //SCAFFOLD
  static const Color scaffoldBackgroundColor = CalendarSurfaces.darkBackground;
  static const Color backgroundColor = Color(0xff333333);
  static const Color dividerColor = Color(0xff898276);
  static const Color cardColor = CalendarSurfaces.darkPanel;

  //ICONS
  static const Color appBarIconsColor = Colors.white;
  static const Color iconColor = primaryColor;

  //BUTTON
  static const Color buttonColor = primaryColor;
  static const Color floatingActionButtonColor = primaryColor;

  static const Color buttonTextColor = Colors.black;
  static const Color buttonDisabledColor = Color(0xFF616161);
  static const Color buttonDisabledTextColor = Colors.white;

  //TEXT
  static const Color bodyTextColor = Color(0xe5ffffff);
  static const Color headlinesTextColor = Color(0xe5ffffff);
  static const Color captionTextColor = Colors.grey;
  static const Color hintTextColor = Color(0xff989898);
  static const Color lightTextColor = Color(0x9E9E9E80);

  // static const Color lightTextColor = Colors.grey;

  //chip
  static const Color chipBackground = primaryColor;
  static const Color chipTextColor = Colors.black87;

  // progress bar indicator
  static const Color progressIndicatorColor = Color(0xFF40A76A);
}
