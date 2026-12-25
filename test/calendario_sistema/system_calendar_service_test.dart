import 'package:calendario2/app/data/model/taskModel.dart';
import 'package:calendario2/app/modules/calendario_sistema/services/system_calendar_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  test('SystemCalendarInfo.fromMap lee los campos del canal nativo', () {
    final info = SystemCalendarInfo.fromMap({
      'id': 5,
      'name': 'Fiestas en España',
      'accountType': 'com.google',
      'color': 0xFF2196F3,
    });
    expect(info.id, 5);
    expect(info.name, 'Fiestas en España');
    expect(info.accountType, 'com.google');
    expect(info.color, 0xFF2196F3);
  });

  group('importación: periodos y calendarios de festivos', () {
    test('los periodos incluyen 90 días y todo el calendario (5 años)', () {
      final days = SystemCalendarService.importPeriods
          .map((p) => p.days)
          .toList();
      expect(days, contains(90));
      expect(days, contains(1825));
    });

    test('isHolidayCalendarName detecta calendarios de festivos', () {
      expect(
        SystemCalendarService.isHolidayCalendarName('Fiestas en España'),
        isTrue,
      );
      expect(SystemCalendarService.isHolidayCalendarName('Holidays'), isTrue);
      expect(SystemCalendarService.isHolidayCalendarName('Trabajo'), isFalse);
      expect(
        SystemCalendarService.isHolidayCalendarName('Cumpleaños'),
        isFalse,
      );
    });
  });

  group('findImportMatch: identidad del evento del sistema', () {
    final start = DateTime(2026, 12, 22, 10).millisecondsSinceEpoch;

    Task importedNote({
      required String eventId,
      int calendarId = 1,
      String title = 'Reunión',
      int? startMs,
    }) => Task(
      id: 1,
      title: title,
      startTimeMilliseconds: startMs ?? start,
      systemEventId: eventId,
      systemCalendarId: calendarId,
    );

    SystemCalendarEvent event({
      required String id,
      int calendarId = 1,
      String title = 'Reunión',
      int? startMs,
    }) => SystemCalendarEvent(
      id: id,
      title: title,
      startMs: startMs ?? start,
      endMs: (startMs ?? start) + 3600000,
      calendarId: calendarId,
    );

    test('mismo título y día pero distinto id NO es duplicado', () {
      final existing = [importedNote(eventId: '99')];
      expect(
        SystemCalendarService.findImportMatch(existing, event(id: '100')),
        isNull,
      );
    });

    test('mismo id, calendario e inicio: coincidencia exacta', () {
      final note = importedNote(eventId: '99');
      expect(
        SystemCalendarService.findImportMatch([note], event(id: '99')),
        same(note),
      );
    });

    test('mismo id con la hora movida: se empareja la única ocurrencia', () {
      final note = importedNote(eventId: '99');
      final moved = event(id: '99', startMs: start + 86400000);
      expect(SystemCalendarService.findImportMatch([note], moved), same(note));
    });

    test('serie recurrente: otra ocurrencia del mismo id es nueva', () {
      final existing = [
        importedNote(eventId: '99'),
        importedNote(eventId: '99', startMs: start + 604800000),
      ];
      final other = event(id: '99', startMs: start + 1209600000);
      expect(SystemCalendarService.findImportMatch(existing, other), isNull);
    });

    test('mismo id en otro calendario no coincide', () {
      final existing = [importedNote(eventId: '99', calendarId: 1)];
      expect(
        SystemCalendarService.findImportMatch(
          existing,
          event(id: '99', calendarId: 2),
        ),
        isNull,
      );
    });

    test('legado sin referencia: empareja por título+día para adoptarla', () {
      final legacy = Task(
        id: 7,
        title: 'Reunión',
        startTimeMilliseconds: start,
      );
      expect(
        SystemCalendarService.findImportMatch([legacy], event(id: '99')),
        same(legacy),
      );
    });
  });

  group('auto-importación', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('desactivada por defecto y tryAutoImport no importa nada', () async {
      expect(await SystemCalendarService.isAutoImportEnabled(), isFalse);
      expect(await SystemCalendarService.tryAutoImport(), 0);
    });

    test('la preferencia se guarda y se lee', () async {
      await SystemCalendarService.setAutoImportEnabled(true);
      expect(await SystemCalendarService.isAutoImportEnabled(), isTrue);
      await SystemCalendarService.setAutoImportEnabled(false);
      expect(await SystemCalendarService.isAutoImportEnabled(), isFalse);
    });
  });
}
