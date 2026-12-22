import 'package:calendario2/app/modules/calendario_sistema/services/system_calendar_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SystemCalendarService claves de deduplicación', () {
    final start = DateTime(2026, 12, 22, 10, 30).millisecondsSinceEpoch;

    test('importKey ignora mayúsculas y espacios, pero no el día', () {
      final sameDay = DateTime(2026, 12, 22, 23, 59).millisecondsSinceEpoch;
      final nextDay = DateTime(2026, 12, 23, 10, 30).millisecondsSinceEpoch;
      expect(
        SystemCalendarService.importKey('  Reunión   equipo ', start),
        SystemCalendarService.importKey('reunión equipo', sameDay),
      );
      expect(
        SystemCalendarService.importKey('Reunión equipo', start),
        isNot(SystemCalendarService.importKey('Reunión equipo', nextDay)),
      );
    });

    test('exportKey distingue el instante exacto', () {
      final oneMinuteLater = start + 60000;
      expect(
        SystemCalendarService.exportKey('Turno', start),
        SystemCalendarService.exportKey(' turno ', start),
      );
      expect(
        SystemCalendarService.exportKey('Turno', start),
        isNot(SystemCalendarService.exportKey('Turno', oneMinuteLater)),
      );
    });
  });

  test('SystemCalendarEvent.fromMap lee los campos del canal nativo', () {
    final event = SystemCalendarEvent.fromMap({
      'id': '42',
      'title': 'Médico',
      'description': 'Revisión',
      'startMs': 1234,
      'endMs': 5678,
      'calendarId': 3,
    });
    expect(event.id, '42');
    expect(event.title, 'Médico');
    expect(event.description, 'Revisión');
    expect(event.startMs, 1234);
    expect(event.endMs, 5678);
    expect(event.calendarId, 3);
  });
}
