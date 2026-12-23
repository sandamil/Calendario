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

    test(
      'occurrenceKey distinguishes calendar, provider event and occurrence',
      () {
        final key = SystemCalendarService.occurrenceKey(3, '42', start);
        expect(key, '3|42|$start');
        expect(SystemCalendarService.occurrenceKey(4, '42', start), isNot(key));
        expect(SystemCalendarService.occurrenceKey(3, '43', start), isNot(key));
        expect(
          SystemCalendarService.occurrenceKey(3, '42', start + 1),
          isNot(key),
        );
      },
    );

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
