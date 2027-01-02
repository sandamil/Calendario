import 'package:material_ui/material_ui.dart';

import '../../config/theme/calendar_surfaces.dart';
export '../../config/theme/calendar_surfaces.dart';
export 'calendar_cards.dart';

class CalendarEntrance extends StatelessWidget {
  const CalendarEntrance({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final duration = CalendarSurfaces.motion(context);
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      duration: duration,
      curve: Curves.easeOutCubic,
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (_, v, content) => Transform.translate(
        offset: Offset(0, 9 * (1 - v)),
        child: Opacity(opacity: v, child: content),
      ),
    );
  }
}

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bg = CalendarSurfaces.background(dark);
    final panel = CalendarSurfaces.panel(dark);
    final accent = CalendarSurfaces.accent(dark);
    final ink = theme.colorScheme.onSurface;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(17),
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: ink.withValues(alpha: .15)),
    );
    return Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor: bg,
        cardColor: panel,
        colorScheme: theme.colorScheme.copyWith(
          primary: accent,
          onPrimary: dark ? CalendarSurfaces.darkBackground : Colors.white,
          surface: panel,
        ),
        appBarTheme: AppBarThemeData(
          backgroundColor: bg,
          foregroundColor: ink,
          scrolledUnderElevation: 0,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: CalendarSurfaces.title(ink)
              .copyWith(fontFamily: 'Roboto'),
          actionsIconTheme: IconThemeData(color: accent),
        ),
        iconTheme: theme.iconTheme.copyWith(color: accent),
        chipTheme: ChipThemeData(
          backgroundColor: bg,
          selectedColor: accent.withValues(alpha: .18),
          secondarySelectedColor: accent.withValues(alpha: .18),
          checkmarkColor: accent,
          showCheckmark: true,
          labelStyle: TextStyle(fontFamily: 'Roboto', fontSize: 14, color: ink),
          secondaryLabelStyle: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: accent,
          ),
          side: BorderSide(color: ink.withValues(alpha: .16)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        switchTheme: SwitchThemeData(
          trackColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.selected) &&
                    !states.contains(WidgetState.disabled)
                ? accent
                : null,
          ),
        ),
        cardTheme: CardThemeData(
          color: panel,
          shape: shape,
          elevation: 0,
          margin: const EdgeInsets.symmetric(vertical: 5),
          clipBehavior: Clip.antiAlias,
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          iconColor: accent,
          titleTextStyle: CalendarSurfaces.title(
            ink,
            15,
          ).copyWith(fontFamily: 'Roboto'),
          subtitleTextStyle: TextStyle(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
          minLeadingWidth: 0,
          horizontalTitleGap: 12,
        ),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: panel,
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: accent, width: 1.5),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: dark
                ? CalendarSurfaces.darkBackground
                : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            minimumSize: const Size(48, 46),
          ),
        ),
        popupMenuTheme: PopupMenuThemeData(color: panel, shape: shape),
        expansionTileTheme: ExpansionTileThemeData(
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: accent,
          expansionAnimationStyle: AnimationStyle(
            duration: CalendarSurfaces.motion(context),
            curve: Curves.easeOutCubic,
          ),
        ),
      ),
      child: CalendarEntrance(child: child),
    );
  }
}
