import 'agenda_fixture.dart';

import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/calendar_agenda_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_ES');
  });

  testWidgets('Acciones del turno en el resumen y cancelación de borrado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cuadranteMapProvider.overrideWith(DemoCalendarMapNotifier.new),
          focusedMonthProvider.overrideWith(DemoFocusedDayNotifier.new),
          notasProvider.overrideWith(DemoSampleNotesNotifier.new),
        ],
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            theme: ThemeData.dark(),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx)
                  .copyWith(textScaler: TextScaler.linear(1.4)),
              child: child!,
            ),
            home: const Scaffold(
              body: CalendarAgendaView(showAddActions: false),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Acciones del turno'));
    await tester.pumpAndSettle();
    for (final label in [
      'Editar',
      'Mover a otro día',
      'Duplicar en otro día',
      'Intercambiar con otro día',
      'Repetir turno…',
      'Eliminar',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Eliminar'));
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('Eliminar turno'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Turno noche'), findsOneWidget);
  });
  testWidgets(
    'la agenda muestra turnos nocturnos y marca que terminan al día siguiente',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cuadranteMapProvider.overrideWith(DemoCalendarMapNotifier.new),
            focusedMonthProvider.overrideWith(DemoFocusedDayNotifier.new),
            notasProvider.overrideWith(DemoSampleNotesNotifier.new),
          ],
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, child) => MaterialApp(home: Scaffold(body: child)),
            child: const CalendarAgendaView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Turno noche'), findsOneWidget);
      expect(find.text('22:00 – 06:00'), findsOneWidget);
      expect(find.text('+1 día'), findsOneWidget);
      expect(find.text('1 turno · 1 nota'), findsOneWidget);
      expect(find.text('Nota del día'), findsOneWidget);
      expect(find.text('Turno'), findsOneWidget);
      expect(find.text('Nota'), findsOneWidget);
    },
  );

  testWidgets(
    'Semana mantiene acciones compactas y táctiles en pantalla estrecha',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 680);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final container = ProviderContainer(
        overrides: [
          cuadranteMapProvider.overrideWith(DemoCalendarMapNotifier.new),
          focusedMonthProvider.overrideWith(DemoFocusedDayNotifier.new),
          notasProvider.overrideWith(DemoSampleNotesNotifier.new),
        ],
      );
      addTearDown(container.dispose);
      final mode = container.read(calendarViewModeProvider.notifier);
      mode.setMode(CalendarViewMode.week);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, child) => MaterialApp(home: Scaffold(body: child)),
            child: const CalendarAgendaView(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Turno'), findsNothing);
      expect(find.text('Nota'), findsNothing);
      for (final label in ['Añadir turno', 'Añadir nota']) {
        final button = find.widgetWithIcon(
          IconButton,
          label == 'Añadir turno'
              ? Icons.more_time_rounded
              : Icons.note_add_outlined,
        );
        expect(find.byTooltip(label), findsOneWidget);
        expect(tester.getSize(button), const Size.square(48));
      }
      mode.setMode(CalendarViewMode.agenda);
      await tester.pumpAndSettle();
      expect(find.text('Turno'), findsOneWidget);
      expect(find.text('Nota'), findsOneWidget);
    },
  );

  testWidgets('el panel de mes muestra eventos sin duplicar botones de alta', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cuadranteMapProvider.overrideWith(DemoCalendarMapNotifier.new),
          focusedMonthProvider.overrideWith(DemoFocusedDayNotifier.new),
          notasProvider.overrideWith(DemoSampleNotesNotifier.new),
        ],
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, child) => MaterialApp(home: Scaffold(body: child)),
          child: const CalendarAgendaView(showAddActions: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Turno noche'), findsOneWidget);
    expect(find.text('Nota del día'), findsOneWidget);
    expect(find.text('Turno'), findsNothing);
    expect(find.text('Nota'), findsNothing);
  });
}
