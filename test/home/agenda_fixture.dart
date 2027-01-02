import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';

class DemoCalendarMapNotifier extends CuadranteMapNotifier {
  @override
  Map<DateTime, List<CuadranteDay>> build() => {
    DateTime(2026, 11, 15): [
      CuadranteDay(
        id: 12,
        cuadranteName: 'Turnos sueltos',
        title: 'N',
        description: 'Turno noche',
        startHour: '22:00',
        endHour: '06:00',
        color: '#bd9648',
        dateTime: DateTime(2026, 11, 15),
      ),
    ],
  };
}

class DemoFocusedDayNotifier extends FocusedMonthNotifier {
  @override
  DateTime build() => DateTime(2026, 11, 15);
}

class DemoSampleNotesNotifier extends NotasNotifier {
  @override
  List<Task> build() => [
    Task(
      id: 45,
      title: 'Nota del día',
      notes: 'Recordatorio importante',
      startTimeMilliseconds: DateTime(2026, 11, 15, 9).millisecondsSinceEpoch,
      isImportant: true,
    ),
  ];
}
