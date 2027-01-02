import 'package:calendario2/app/modules/home/providers/calendar_window.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/calendar_view_mode_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Opciones, gestos y estilos del calendario', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await MySharedPref.init();
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final day = DateTime(2027, 3, 15);
    c.read(focusedMonthProvider.notifier).setFocusedDay(day);
    c.read(cuadranteMapProvider.notifier).setMap({
      day: [CuadranteDay(cuadranteName: 'Hospital', title: 'M', dateTime: day)],
    });
    var pdf = 0, today = 0, share = 0, calendars = 0;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: [
                CalendarViewModeSelector(
                  onWork: () {},
                  onToday: () => today++,
                  onShare: () => share++,
                  onPdf: () => pdf++,
                  onCalendars: () => calendars++,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final button = find.byTooltip('Opciones del calendario');
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    for (final (label, mode) in [
      ('Semana', CalendarViewMode.week),
      ('Agenda', CalendarViewMode.agenda),
      ('Mes', CalendarViewMode.month),
    ]) {
      await tap(button);
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tap(find.text(label));
      expect(c.read(calendarViewModeProvider), mode);
    }
    for (final label in [
      'Hoy',
      'Imprimir y compartir PDF',
      'Compartir calendario',
      'Mis calendarios',
    ]) {
      await tap(button);
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tap(find.text(label));
    }
    expect([today, share, calendars, pdf], [1, 1, 1, 1]);
    await tap(button);
    await tap(find.text('Hospital'));
    expect(c.read(visibleShiftsProvider)[day], isNull);
    expect(c.read(cuadranteMapProvider)[day], hasLength(1));
    await tap(find.text('Hospital'));
    expect(c.read(visibleShiftsProvider)[day], hasLength(1));
    await tap(find.byTooltip('Cerrar'));
    await tester.drag(button, const Offset(-100, 0));
    await tester.pumpAndSettle();
    await tap(find.text('Personalizar'));
    await tap(find.text('Hora de inicio'));
    await tap(find.text('Eventos'));
    await tap(find.text('Punto'));
    await tap(find.text('Turnos'));
    await tap(find.text('Vibrante'));
    expect(MySharedPref.gridStyle.take(3), ['time', 'dot', 'vivid']);
    await tap(find.text('Más'));
    await tap(find.text('Restablecer aspecto'));
    expect(c.read(gridStyleProvider), defaultGridStyle);
    await tap(find.byTooltip('Listo'));
    await tap(button);
    await tap(find.text('Año'));
    await tap(find.text('Marzo'));
    expect(c.read(focusedMonthProvider).month, 3);
    await tap(button);
    await tester.drag(find.text('Vista del calendario'), const Offset(110, 0));
    await tester.pumpAndSettle();
    expect(find.text('Vista del calendario'), findsNothing);
  });
}
