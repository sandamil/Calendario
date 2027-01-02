import 'dart:convert';

import 'turno_type.dart';

/// Accept both the RGB defaults and ARGB values written by the shift editor.
String? shiftHex(Object? raw) {
  if (raw is! String) return null;
  final hex = raw.trim().toLowerCase().replaceFirst(RegExp(r'^(#|0x)'), '');
  if (!RegExp(r'^(?:[0-9a-f]{6}|[0-9a-f]{8})$').hasMatch(hex)) return null;
  return hex.length == 8 ? hex : 'ff$hex';
}

String _text(Object? value) => value?.toString().trim() ?? '';
String _hour(Object? value) {
  final text = _text(value);
  final m = RegExp(r'^(\d{1,2}):(\d\d)(?::00)?$').firstMatch(text);
  return m == null ? text : '${m[1]!.padLeft(2, '0')}:${m[2]}';
}

String shiftSignature(TurnoType type) => jsonEncode([
  _text(type.title).toUpperCase(),
  _text(type.description).toUpperCase(),
  _hour(type.startHour),
  _hour(type.endHour),
]);

TurnoType? receivedType(Map<String, dynamic> row, Object? fallback) {
  final title = _text(row['title']);
  if (title.isEmpty || row['is_deleted'] == true) return null;
  return TurnoType(
    title: title,
    description: _text(row['description']),
    startHour: _hour(row['start_hour']),
    endHour: _hour(row['end_hour']),
    color: shiftHex(row['color']) ?? shiftHex(fallback) ?? 'ff607d8b',
  );
}

typedef ShiftBinding = ({int id, String? original});
typedef ShiftCatalog = ({bool added, Map<String, ShiftBinding> links});
String bindingKey(String uid, String calendar, TurnoType type) =>
    'sharedShift:${jsonEncode([uid, calendar, shiftSignature(type)])}';
