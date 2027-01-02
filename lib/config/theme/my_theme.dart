import 'calendar_surfaces.dart';

import 'package:material_ui/material_ui.dart';

import '../../app/data/local/my_shared_pref.dart';

import 'dark_theme_colors.dart';
import 'light_theme_colors.dart';
import 'my_colors.dart';
import 'my_styles.dart';

class MyTheme {
  static ThemeData getThemeData({required bool isLight}) {
    final accent = CalendarSurfaces.accent(!isLight);
    final onAccent = isLight ? Colors.white : CalendarSurfaces.darkBackground;
    final ink = isLight ? const Color(0xff191a1e) : const Color(0xfff2f3f7);
    final panel = CalendarSurfaces.panel(!isLight);
    final bg = CalendarSurfaces.background(!isLight);
    return ThemeData(
      popupMenuTheme: PopupMenuThemeData(
        position: PopupMenuPosition.under,
        color: panel,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: isLight ? .14 : .34),
        elevation: 4,
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: ink.withValues(alpha: .12)),
        ),
        iconColor: accent,
      ),
      useMaterial3: true,
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: isLight ? LightThemeColors.cardColor : DarkThemeColors.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        titleTextStyle: CalendarSurfaces.title(
          ink,
          19,
        ).copyWith(fontFamily: 'Roboto'),

        backgroundColor: isLight
            ? LightThemeColors.cardColor
            : DarkThemeColors.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        constraints: const BoxConstraints(maxWidth: 680),
        dragHandleSize: const Size(38, 4),

        backgroundColor: isLight
            ? LightThemeColors.cardColor
            : DarkThemeColors.cardColor,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),

      // main color (app bar,tabs..etc)
      primaryColor: accent,
      // secondary color (for checkbox,float button, radio..etc)
      // accentColor: isLight ? LightThemeColors.accentColor : DarkThemeColors.accentColor,
      // color contrast (if the theme is dark text should be white for example)
      brightness: isLight ? Brightness.light : Brightness.dark,
      // card widget background color
      cardColor: isLight
          ? LightThemeColors.cardColor
          : DarkThemeColors.cardColor,

      // divider color
      dividerColor: isLight
          ? LightThemeColors.dividerColor
          : DarkThemeColors.dividerColor,

      /// app background color
      scaffoldBackgroundColor: isLight
          ? LightThemeColors.scaffoldBackgroundColor
          : DarkThemeColors.scaffoldBackgroundColor,
      colorScheme: isLight
          ? ColorScheme.light(
              primary: accent,
              onPrimary: onAccent,
              secondary: accent,
              onSecondary: onAccent,
              surface: LightThemeColors.cardColor,
              onSurface: LightThemeColors.bodyTextColor,
              surfaceContainerLowest: LightThemeColors.backgroundColor,
              error: const Color(0xffb3261e),
              onError: Colors.white,
            )
          : ColorScheme.dark(
              primary: accent,
              onPrimary: onAccent,
              secondary: accent,
              onSecondary: onAccent,
              surface: DarkThemeColors.cardColor,
              onSurface: DarkThemeColors.bodyTextColor,
              surfaceContainerLowest: DarkThemeColors.backgroundColor,
              error: const Color(0xffffb4ab),
              onError: const Color(0xff690005),
            ),

      datePickerTheme: DatePickerThemeData(
        backgroundColor: isLight
            ? LightThemeColors.cardColor
            : DarkThemeColors.cardColor,
        headerBackgroundColor: accent,
        headerForegroundColor: onAccent,
        surfaceTintColor: Colors.transparent,
        todayForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? onAccent : accent,
        ),
        todayBorder: BorderSide(color: accent),
        yearForegroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return onAccent;
          }
          return isLight
              ? LightThemeColors.bodyTextColor
              : DarkThemeColors.bodyTextColor;
        }),
        yearBackgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return accent;
          }
          return Colors.transparent;
        }),
        dayForegroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return onAccent;
          }
          if (states.contains(WidgetState.disabled)) {
            return isLight ? Colors.black38 : Colors.white30;
          }
          return isLight
              ? LightThemeColors.bodyTextColor
              : DarkThemeColors.bodyTextColor;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return accent;
          }
          return Colors.transparent;
        }),
        confirmButtonStyle: TextButton.styleFrom(foregroundColor: accent),
        cancelButtonStyle: TextButton.styleFrom(foregroundColor: accent),
      ),

      // progress bar theme
      progressIndicatorTheme: ProgressIndicatorThemeData(color: accent),

      // appBar theme
      appBarTheme: MyStyles.getAppBarTheme(isLightTheme: isLight),

      // elevated button theme
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),

      // text theme
      textTheme: MyStyles.getTextTheme(isLightTheme: isLight),

      // chip theme
      chipTheme: ChipThemeData(
        backgroundColor: panel,
        selectedColor: accent.withValues(alpha: .17),
        secondarySelectedColor: accent.withValues(alpha: .17),
        checkmarkColor: accent,
        labelStyle: TextStyle(color: ink, fontSize: 14),
        secondaryLabelStyle: TextStyle(color: accent, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        side: BorderSide(color: ink.withValues(alpha: .18)),
      ),

      // icon theme
      iconTheme: IconThemeData(color: accent),

      // textButton theme
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          minimumSize: const Size(48, 48),
        ),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: onAccent,
      ),

      // timePicker theme
      timePickerTheme: TimePickerThemeData(
        backgroundColor: panel,
        dialBackgroundColor: bg,
        dialHandColor: accent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),

      // timePicker theme
      inputDecorationTheme: InputDecorationTheme(
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
        floatingLabelStyle: TextStyle(color: accent),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return onAccent;
          }
          return isLight ? Colors.grey.shade500 : Colors.grey.shade400;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return accent;
          }
          return isLight ? Colors.black26 : Colors.white24;
        }),
      ),

      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.disabled)) {
            return isLight ? Colors.black38 : Colors.white30;
          }
          return accent;
        }),
      ),
    );
  }

  static Color getSwitchColorThumb(Set<WidgetState> states) {
    if (states.contains(WidgetState.selected)) {
      return const Color(0xFF303030);
    }

    return Colors.grey;
  }

  static Color getSwitchTrackColor(Set<WidgetState> states) {
    const Set<WidgetState> interactiveStates = <WidgetState>{
      WidgetState.pressed,
      WidgetState.hovered,
      WidgetState.focused,
    };

    if (states.any(interactiveStates.contains)) {
      return const Color(0xFF505050);
    }

    if (states.contains(WidgetState.selected)) {
      return primaryColor;
    }

    return const Color(0xFF353535);
  }

  bool get getThemeIsLight => MySharedPref.getThemeIsLight();
}

// const Map<String, Color> dayColors = {
//   '': Colors.black,
//   'day': Colors.black,
//   'today': Colors.black38,
//   'selected': Colors.white,
//   'weekend': Colors.red,
//   'outside': Colors.grey,
// }
