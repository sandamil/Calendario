import 'package:web/web.dart' as web;

import 'dark_theme_colors.dart';
import 'light_theme_colors.dart';

void updatePageBackground(bool light) {
  final background = light
      ? LightThemeColors.scaffoldBackgroundColor
      : DarkThemeColors.scaffoldBackgroundColor;
  final rgb = background.toARGB32() & 0xffffff;
  final color = '#${rgb.toRadixString(16).padLeft(6, '0')}';
  final document = web.document;
  (document.documentElement as web.HTMLElement).style.setProperty(
    '--calendar-bg',
    color,
  );
  document
      .querySelector('meta[name="theme-color"]')
      ?.setAttribute('content', color);
  document
      .querySelector('meta[name="apple-mobile-web-app-status-bar-style"]')
      ?.setAttribute('content', light ? 'default' : 'black-translucent');
}
