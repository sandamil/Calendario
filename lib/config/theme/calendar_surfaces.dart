import 'package:material_ui/material_ui.dart';

abstract final class CalendarSurfaces {
  static const lightBackground = Color(0xfff3f4f8),
      darkBackground = Color(0xff111215);
  static const lightPanel = Colors.white, darkPanel = Color(0xff202126);
  static Color accent(bool dark) =>
      dark ? const Color(0xff99c2ff) : const Color(0xff205fae);
  static TextStyle title(Color ink, [double size = 20]) => TextStyle(
    color: ink,
    fontSize: size,
    fontWeight: FontWeight.w700,
    letterSpacing: -.25,
  );
  static Duration motion(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 170);
  static Divider divider(Color ink) => Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: ink.withValues(alpha: .11),
  );

  static Color background(bool dark) => dark ? darkBackground : lightBackground;
  static Color panel(bool dark) => dark ? darkPanel : lightPanel;
}
