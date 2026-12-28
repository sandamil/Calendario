import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/table_calendar.dart';
import 'package:calendario2/app/modules/sync/services/spaces.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'El índice local se reutiliza sin modificar los turnos al añadir eventos',
    () {
      final day = DateTime(2026, 1, 1);
      final next = DateTime(2026, 1, 2);
      final local = {
        day: [CuadranteDay(cuadranteName: 'Privado')],
        next: [CuadranteDay()],
      };
      final event = CloudEvent(
        {'name': 'Casa', 'color': '#ffffff'},
        {'title': 'Test', 'shift_date': '2026-01-01'},
        false,
      );
      expect(mergeCalendarDays(local, [], null), same(local));
      final merged = mergeCalendarDays(local, [event, event], null);
      expect(merged[next], same(local[next]));
      expect(merged[day], hasLength(3));
      expect(
        mergeCalendarDays(local, [event], 'Privado')[day]!.single.title,
        'Test',
      );
      expect(local[day], hasLength(1));
    },
  );
  testWidgets('Pausa el refresco en segundo plano y lo solicita al volver', (
    tester,
  ) async {
    final b = tester.binding;
    b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    var calls = 0;
    final stop = scheduleSpaceRefresh(() => calls++);
    await tester.pump(const Duration(seconds: 30));
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    b.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 10));
    expect(calls, 0);
    b.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    b.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    b.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(calls, 1);
    stop();
    await tester.pump(const Duration(minutes: 2));
    expect(calls, 1);
  });
  testWidgets('El refresco en primer plano vence al minuto', (tester) async {
    var calls = 0;
    final stop = scheduleSpaceRefresh(() => calls++);
    await tester.pump(const Duration(seconds: 59));
    expect(calls, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(calls, 1);
    stop();
  });
}
