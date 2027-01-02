import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('calendarEditDepth')
external set _depth(int value);
int _count = 0;
void calendarEditing(bool open) {
  _count = (_count + (open ? 1 : -1)).clamp(0, 100);
  _depth = _count;
  final root = web.document.documentElement;
  if (_count > 0) {
    root?.setAttribute('data-editing', '');
  } else {
    root?.removeAttribute('data-editing');
  }
}
