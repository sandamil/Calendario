import 'package:calendario2/app/modules/notas/providers/add_nota_provider.dart';
import 'package:calendario2/app/modules/notas/services/ics_service.dart';
import 'package:calendario2/app/modules/notas/services/notificaciones_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'los avisos recurrentes reutilizan sus identificadores sin pisar otros',
    () {
      expect(planNoteIds(8, 3, [-2000000000], {-2000000000, -1999999999}), [
        8,
        -2000000000,
        -1999999998,
      ]);
      expect(planNoteIds(8, 1, [-2000000000], {}), [8]);
    },
  );
  test('no anticipar series futuras al activar la repetición de Android', () {
    final hoy = DateTime(2027, 1, 1, 9);
    expect(
      NotificacionesService.repeticion('daily', DateTime(2027, 1, 3, 9), hoy),
      isNull,
    );
    expect(
      NotificacionesService.repeticion('daily', DateTime(2027, 1, 2, 9), hoy),
      isNotNull,
    );
    expect(
      NotificacionesService.repeticion(
        'monthly',
        DateTime(2027, 1, 31, 9),
        hoy,
      ),
      isNull,
    );
  });
  test('El día UTC de TableCalendar inicia una nota a medianoche local', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    for (final month in [1, 3, 7, 10]) {
      c
          .read(addNotaProvider.notifier)
          .setInitialDate(DateTime.utc(2027, month, 28));
      final state = c.read(addNotaProvider);
      expect(state.startTime, DateTime(2027, month, 28));
      expect(state.endTime, state.startTime);
      expect(state.alarmTime, state.startTime);
    }
  });
  test('La siguiente alarma mensual conserva el día de origen', () {
    final dates = NotificacionesService.proximas(
      DateTime(2027, 1, 31, 9),
      'monthly',
      DateTime(2027, 2),
    );
    expect(dates.take(3), [
      DateTime(2027, 2, 28, 9),
      DateTime(2027, 3, 31, 9),
      DateTime(2027, 4, 30, 9),
    ]);
    expect(
      NotificacionesService.proximas(DateTime(2027), '', DateTime(2028)),
      isEmpty,
    );
  });
  test('Zona de Madrid y reglas ICS', () {
    const text =
        'BEGIN:VEVENT\nDTSTART;TZID=Europe/Madrid:20270701T120000\nRRULE:FREQ=WEEKLY\nEND:VEVENT';
    final note = IcsService.importTasks(text).single;
    expect(
      note.startTimeMilliseconds,
      DateTime.utc(2027, 7, 1, 10).millisecondsSinceEpoch,
    );
    expect(note.recurrence, 'weekly');
    final warnings = <String>[];
    expect(
      IcsService.importTasks(
        text.replaceFirst('WEEKLY', 'DAILY;COUNT=3'),
        warnings: warnings,
      ).single.recurrence,
      isEmpty,
    );
    expect(warnings, isNotEmpty);
  });
}
