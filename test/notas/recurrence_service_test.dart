import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/services/recurrence_service.dart';
import 'package:flutter_test/flutter_test.dart';

Task _task(DateTime start, {String recurrence = '', int durationHours = 1}) {
  return Task(
    id: 7,
    title: 'Nota recurrente',
    startTimeMilliseconds: start.millisecondsSinceEpoch,
    endTimeMilliseconds: start
        .add(Duration(hours: durationHours))
        .millisecondsSinceEpoch,
    recurrence: recurrence,
  );
}

void main() {
  group('RecurrenceService.expand', () {
    test('sin repetir devuelve solo la ocurrencia dentro de la ventana', () {
      final base = _task(DateTime(2026, 12, 22, 9));
      final inside = RecurrenceService.expand(
        base,
        DateTime(2026, 12, 22),
        DateTime(2026, 12, 23),
      );
      final outside = RecurrenceService.expand(
        base,
        DateTime(2026, 12, 23),
        DateTime(2026, 12, 24),
      );
      expect(inside, hasLength(1));
      expect(outside, isEmpty);
    });

    test('daily expande cada día conservando duración e id', () {
      final base = _task(DateTime(2026, 12, 20, 9), recurrence: 'daily');
      final occurrences = RecurrenceService.expand(
        base,
        DateTime(2026, 12, 22),
        DateTime(2026, 12, 25),
      );
      expect(occurrences.length, 3);
      expect(occurrences.map((t) => t.startTimeMilliseconds), [
        DateTime(2026, 12, 22, 9).millisecondsSinceEpoch,
        DateTime(2026, 12, 23, 9).millisecondsSinceEpoch,
        DateTime(2026, 12, 24, 9).millisecondsSinceEpoch,
      ]);
      expect(
        occurrences.every((t) => t.id == 7 && t.recurrence == 'daily'),
        isTrue,
      );
      final duration =
          occurrences.first.endTimeMilliseconds! -
          occurrences.first.startTimeMilliseconds!;
      expect(duration, const Duration(hours: 1).inMilliseconds);
    });

    test('weekly expande cada 7 días', () {
      final base = _task(DateTime(2026, 12, 1, 18, 30), recurrence: 'weekly');
      final occurrences = RecurrenceService.expand(
        base,
        DateTime(2026, 12, 1),
        DateTime(2027, 1, 1),
      );
      expect(
        occurrences.map((t) {
          final d = DateTime.fromMillisecondsSinceEpoch(
            t.startTimeMilliseconds!,
          );
          return d.day;
        }),
        [1, 8, 15, 22, 29],
      );
    });

    test('monthly ajusta al último día del mes cuando no existe el 31', () {
      final base = _task(DateTime(2026, 1, 31, 10), recurrence: 'monthly');
      final occurrences = RecurrenceService.expand(
        base,
        DateTime(2026, 1, 1),
        DateTime(2026, 5, 1),
      );
      expect(
        occurrences.map((t) {
          final d = DateTime.fromMillisecondsSinceEpoch(
            t.startTimeMilliseconds!,
          );
          return '${d.month}-${d.day}';
        }),
        ['1-31', '2-28', '3-31', '4-30'],
      );
    });

    test('yearly en 29 de febrero cae el 28 en años no bisiestos', () {
      final base = _task(DateTime(2024, 2, 29, 8), recurrence: 'yearly');
      final occurrences = RecurrenceService.expand(
        base,
        DateTime(2024, 1, 1),
        DateTime(2027, 1, 1),
      );
      expect(
        occurrences.map((t) {
          final d = DateTime.fromMillisecondsSinceEpoch(
            t.startTimeMilliseconds!,
          );
          return '${d.year}-${d.month}-${d.day}';
        }),
        ['2024-2-29', '2025-2-28', '2026-2-28'],
      );
    });

    test('una nota recurrente muy antigua no bloquea la expansión', () {
      final base = _task(DateTime(2000, 1, 3, 9), recurrence: 'weekly');
      final occurrences = RecurrenceService.expand(
        base,
        DateTime(2026, 12, 21),
        DateTime(2026, 12, 28),
      );
      expect(occurrences, hasLength(1));
      expect(
        DateTime.fromMillisecondsSinceEpoch(
          occurrences.single.startTimeMilliseconds!,
        ),
        DateTime(2026, 12, 21, 9),
      );
    });
  });

  group('RecurrenceService.nextOccurrenceStart', () {
    test('devuelve la próxima ocurrencia en o después de la fecha dada', () {
      final base = _task(DateTime(2026, 12, 20, 9), recurrence: 'daily');
      expect(
        RecurrenceService.nextOccurrenceStart(base, DateTime(2026, 12, 22, 10)),
        DateTime(2026, 12, 23, 9),
      );
      expect(
        RecurrenceService.nextOccurrenceStart(base, DateTime(2026, 12, 22, 9)),
        DateTime(2026, 12, 22, 9),
      );
    });

    test('para notas sin repetir devuelve null si ya pasó', () {
      final base = _task(DateTime(2026, 12, 20, 9));
      expect(
        RecurrenceService.nextOccurrenceStart(base, DateTime(2026, 12, 22)),
        isNull,
      );
    });
  });

  test('Task serializa recurrence en toMap/fromMap y toJson/fromJson', () {
    final task = _task(DateTime(2026, 12, 22, 9), recurrence: 'weekly');
    expect(Task.fromMap(task.toMap()).recurrence, 'weekly');
    expect(Task.fromJson(task.toJson()).recurrence, 'weekly');
    expect(_task(DateTime(2026, 12, 22)).recurrence, '');
  });
}
