import 'dart:js_interop';

@JS('calendarEditDepth')
external set _depth(int value);
int _count = 0;
void calendarEditing(bool open) {
  _count = (_count + (open ? 1 : -1)).clamp(0, 100);
  _depth = _count;
}
