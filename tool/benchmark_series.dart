import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/services/recurrence_service.dart';

void main() {
  final series = List.generate(
    80,
    (index) => Task(
      id: index,
      title: 'Prueba $index',
      startTimeMilliseconds: DateTime(2001, 1, 1, 9).millisecondsSinceEpoch,
      recurrence: 'daily',
    ),
  );
  int run() {
    var count = 0;
    for (var month = 1; month <= 30; month++) {
      final begin = DateTime(2027, month);
      final end = DateTime(2027, month + 1);
      final events = RecurrenceService.expandAll(series, begin, end);
      if (events.length != series.length * DateTime(2027, month + 1, 0).day) {
        throw StateError('Mes incompleto');
      }
      count += events.length;
    }
    return count;
  }

  run();
  final watch = Stopwatch()..start();
  final n = run();
  watch.stop();
  // ignore: avoid_print
  print(
    '30 meses, $n fechas en ${watch.elapsedMilliseconds} ms (VM local, sin interfaz)',
  );
}
