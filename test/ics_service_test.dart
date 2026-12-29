import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/services/ics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('aviso opcional no sobrescribe la descripción del evento', () {
    final n = Task(
      title: 'Cita',
      notes: 'Original',
      startTimeMilliseconds: 1800000000000,
      alarmaTimestamp: 1799999400000,
      isAlarmaCreated: true,
    );
    expect(IcsService.exportTasks([n]), isNot(contains('VALARM')));
    final file = IcsService.exportTasks([n], includeReminders: true);
    expect(file, contains('TRIGGER:-PT600S'));
    expect(IcsService.importTasks(file).single.notes, 'Original');
    n.isCompleted = true;
    expect(
      IcsService.exportTasks([n], includeReminders: true),
      isNot(contains('VALARM')),
    );
  });

  group('IcsService.exportTasks', () {
    test('genera un VEVENT por nota con escapes', () {
      final ics = IcsService.exportTasks([
        Task(
          id: 7,
          title: 'Dentista, revisión',
          site: 'Clínica; Sonrisa',
          notes: 'Traer tarjeta\nAyunas',
          startTimeMilliseconds: DateTime.utc(
            2026,
            1,
            2,
            10,
          ).millisecondsSinceEpoch,
          endTimeMilliseconds: DateTime.utc(
            2026,
            1,
            2,
            11,
          ).millisecondsSinceEpoch,
        ),
        Task(title: 'Sin fecha'),
      ]);

      expect(ics, contains('BEGIN:VCALENDAR'));
      expect(ics, contains('SUMMARY:Dentista\\, revisión'));
      expect(ics, contains('LOCATION:Clínica\\; Sonrisa'));
      expect(ics, contains('DESCRIPTION:Traer tarjeta\\nAyunas'));
      expect(ics, contains('DTSTART:20260102T100000Z'));
      expect(ics, contains('DTEND:20260102T110000Z'));
      // La nota sin fecha se omite.
      expect(ics, contains('BEGIN:VEVENT'));
      expect(ics.split('BEGIN:VEVENT').length - 1, 1);
    });
  });

  group('IcsService.importTasks', () {
    test('importa eventos con hora UTC, todo el día y líneas continuadas', () {
      const ics = '''
BEGIN:VCALENDAR\r
VERSION:2.0\r
BEGIN:VEVENT\r
UID:cita-1@otragenda\r
DTSTART:20260102T090000Z\r
DTEND:20260102T100000Z\r
SUMMARY:Cita médica\r
LOCATION:Hospital General\r
DESCRIPTION:Traer tarjeta SIP\r
 y DNI\r
END:VEVENT\r
BEGIN:VEVENT\r
UID:guardia-1@otragenda\r
DTSTART;VALUE=DATE:20261225\r
SUMMARY:Guardia Navidad\r
END:VEVENT\r
END:VCALENDAR\r
''';
      final tasks = IcsService.importTasks(ics);

      expect(tasks, hasLength(2));
      expect(tasks[0].title, 'Cita médica');
      expect(tasks[0].site, 'Hospital General');
      expect(tasks[0].notes, 'Traer tarjeta SIPy DNI');
      expect(
        tasks[0].startTimeMilliseconds,
        DateTime.utc(2026, 1, 2, 9).millisecondsSinceEpoch,
      );
      expect(tasks[1].title, 'Guardia Navidad');
      expect(
        tasks[1].startTimeMilliseconds,
        DateTime(2026, 12, 25).millisecondsSinceEpoch,
      );
    });

    test('exportar e importar conserva título, lugar y fechas', () {
      final original = Task(
        id: 3,
        title: 'Cumpleaños de Ana',
        site: 'Restaurante Pepe',
        notes: 'Regalo: libro',
        startTimeMilliseconds: DateTime.utc(
          2026,
          5,
          1,
          18,
          30,
        ).millisecondsSinceEpoch,
        endTimeMilliseconds: DateTime.utc(
          2026,
          5,
          1,
          20,
        ).millisecondsSinceEpoch,
      );

      final imported = IcsService.importTasks(
        IcsService.exportTasks([original]),
      );

      expect(imported, hasLength(1));
      expect(imported.single.title, original.title);
      expect(imported.single.site, original.site);
      expect(imported.single.notes, original.notes);
      expect(
        imported.single.startTimeMilliseconds,
        original.startTimeMilliseconds,
      );
      expect(imported.single.endTimeMilliseconds, original.endTimeMilliseconds);
    });
  });
}
