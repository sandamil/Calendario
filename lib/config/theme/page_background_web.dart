import 'package:web/web.dart' as web;

import 'calendar_surfaces.dart';

void updatePageBackground(bool light) {
  final background = CalendarSurfaces.background(!light);
  final rgb = background.toARGB32() & 0xffffff;
  final color = '#${rgb.toRadixString(16).padLeft(6, '0')}';
  final document = web.document;
  document.documentElement?.setAttribute(
    'data-theme',
    light ? 'light' : 'dark',
  );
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
