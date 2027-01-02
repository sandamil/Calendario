import 'package:material_ui/material_ui.dart';
import 'calendar_surfaces.dart';

// TODO add your light theme colors palette
class LightThemeColors
{
  //dark swatch
  static const Color primaryColor = Color(0xFFFF9800);
  static const Color primaryColor50 = Color(0x80FFA500);
  static const Color accentColor = Color(0xFFFF9800);

  //APPBAR
  static const Color appBarColor = CalendarSurfaces.lightBackground;

  //SCAFFOLD
  static const Color scaffoldBackgroundColor = CalendarSurfaces.lightBackground;
  static const Color backgroundColor = Color(0xfff3f3f3);
  static const Color dividerColor = Color(0xffd2d0d0);
  static const Color cardColor = CalendarSurfaces.lightPanel;

  //ICONS
  static const Color appBarIconsColor = Colors.black;
  static const Color iconColor = primaryColor;

  //BUTTON
  static const Color buttonColor = primaryColor;
  static const Color floatingActionButtonColor = primaryColor;

  static const Color buttonTextColor = Colors.black;
  static const Color buttonDisabledColor = Color(0xFFE0E0E0);
  static const Color buttonDisabledTextColor = Color(0xFF424242);

  //TEXT
  static const Color bodyTextColor = Colors.black;
  static const Color headlinesTextColor = Colors.black;
  static const Color captionTextColor = Colors.grey;
  static const Color hintTextColor =  Color(0xff686868);
  static const Color darkTextColor = Color(0xFF005D72);

  //chip
  static const Color chipBackground = primaryColor;
  static const Color chipTextColor = Colors.black87;

  // progress bar indicator
  static const Color progressIndicatorColor = Color(0xFF40A76A);
}