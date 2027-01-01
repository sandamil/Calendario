import 'package:calendario2/app/data/local/my_shared_pref.dart';

import 'dart:async';

import 'package:calendario2/app/modules/home/providers/calendar_window.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/modules/home/utils/civil_day.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/calendar_brush.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/table_calendar.dart';
import 'package:calendario2/app/modules/festivos/providers/festivos_provider.dart';
import 'package:calendario2/app/modules/sync/services/spaces.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es'));
  test('Medianoche local, horarios estacionales y límites', () {
    for (final date in [
      DateTime.utc(2027, 3, 28),
      DateTime.utc(2027, 10, 31),
      DateTime.utc(2028, 2, 29),
    ]) {
      final d = civilDay(date);
      expect(advanceCalendar(d, 1), DateTime(d.year, d.month, d.day + 1));
      final start = DateTime(
        d.year,
        d.month,
        d.day,
        0,
        30,
      ).millisecondsSinceEpoch;
      final note = Task(
        startTimeMilliseconds: start,
        endTimeMilliseconds: start + 3600000,
        alarmaTimestamp: start - 300000,
      );
      final moved = movedNote(note, civilDay(d, 1));
      expect(
        DateTime.fromMillisecondsSinceEpoch(moved.startTimeMilliseconds!).hour,
        0,
      );
      expect(moved.startTimeMilliseconds! - moved.alarmaTimestamp!, 300000);
      expect(
        moved.endTimeMilliseconds! - moved.startTimeMilliseconds!,
        3600000,
      );
      expect(NoteIndex([note, moved]).between(d, civilDay(d, 1), null)[d], [
        note,
      ]);
    }
    expect(advanceCalendar(calendarLast, 1), calendarLast);
    expect(advanceCalendar(calendarFirst, -1), calendarFirst);
  });
  test('Series y notas simples se ordenan y respetan un calendario oculto', () {
    final first = DateTime(2027, 3, 27);
    final index = NoteIndex([
      Task(
        title: 'Serie',
        recurrence: 'daily',
        startTimeMilliseconds: first.millisecondsSinceEpoch,
      ),
      Task(
        title: 'Privada',
        syncRevision: 1,
        startTimeMilliseconds: DateTime(2027, 3, 28, 1).millisecondsSinceEpoch,
      ),
    ]);
    final mask = Spaces(
      'u',
      {
        'calendars': [
          {'legacy': true, 'id': 'x', 'name': 'Trabajo'},
        ],
        'audiences': [],
      },
      {'x'},
    );
    final end = DateTime(2027, 3, 30);
    final all = index.between(first, end, null);
    expect(all.length, 3);
    expect(all[DateTime(2027, 3, 28)]!.last.title, 'Privada');
    expect(
      index.between(first, end, mask)[DateTime(2027, 3, 28)]!.single.title,
      'Serie',
    );
  });
  test('10 000 notas, 30 selecciones y 12 ventanas', () {
    final data = List.generate(
      10000,
      (i) => Task(
        startTimeMilliseconds: DateTime(
          2010,
          1,
          i + 1,
          0,
          30,
        ).millisecondsSinceEpoch,
      ),
    );
    final watch = Stopwatch()..start();
    final index = NoteIndex(data);
    final build = watch.elapsedMicroseconds;
    watch.reset();
    for (var month = 1; month <= 12; month++) {
      final result = index.between(
        DateTime(2027, month - 1),
        DateTime(2027, month + 2),
        null,
      );
      for (var i = 1; i <= 30; i++) {
        expect(result[DateTime(2027, month, i)], hasLength(1));
      }
    }
    debugPrint(
      'Índice 10k en $build µs, 12 ventanas con comprobaciones en ${watch.elapsedMicroseconds} µs',
    );
  });
  test(
    'Ventanas remotas contiguas, refresco, error y respuesta tardía',
    () async {
      final cache = CloudWindow();
      final ranges = <(DateTime, DateTime)>[];
      Future<List<CloudEvent>> read(DateTime a, DateTime b) async {
        ranges.add((a, b));
        return [];
      }

      DateTime m(int n) => DateTime(2027, n);
      await cache.read(m(1), read);
      await cache.read(m(2), read);
      expect(ranges, [(m(0), m(3)), (m(3), m(4))]);
      await cache.read(m(2), read);
      expect(ranges.last, (m(1), m(4)));
      final pending = Completer<List<CloudEvent>>();
      final slow = cache.read(m(3), (a, b) => pending.future);
      await cache.read(m(5), read);
      pending.complete([]);
      await slow;
      await cache.read(m(4), read);
      expect(ranges.last, (m(3), m(4)));
      await expectLater(
        cache.read(m(5), (a, b) async => throw StateError('offline')),
        throwsStateError,
      );
      await cache.read(m(5), read);
      expect(ranges.last, (m(4), m(7)));
    },
  );
  testWidgets('Pulsación larga y gesto horizontal de una página', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await MySharedPref.init();
    final c = ProviderContainer(
      overrides: [festivosPorDiaProvider.overrideWith((ref) async => {})],
    );
    addTearDown(c.dispose);
    c
        .read(focusedMonthProvider.notifier)
        .setFocusedDay(DateTime.utc(2027, 3, 15));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, child) => MaterialApp(home: Scaffold(body: child)),
          child: const TableCalendarWidget(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final window = c.read(visibleNotesProvider);
    c
        .read(focusedMonthProvider.notifier)
        .setFocusedDay(DateTime.utc(2027, 3, 16));
    await tester.pumpAndSettle();
    expect(c.read(visibleNotesProvider), same(window));
    await tester.longPress(find.text('16').first);
    await tester.pumpAndSettle();
    expect(find.text('Pintar turnos locales'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(TableCalendarWidget)),
    );
    await gesture.moveBy(const Offset(-38, 0));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(c.read(focusedMonthProvider).month, 3);
    await tester.drag(find.byType(TableCalendarWidget), const Offset(-550, 0));
    await tester.pumpAndSettle();
    expect(c.read(focusedMonthProvider).month, 4);
  });
  testWidgets('Pintar y desmarcar sin guardar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BrushGrid(
          day: DateTime(2027, 3, 1),
          title: 'Turnos',
          single: false,
        ),
      ),
    );
    await tester.tap(find.text('12'));
    await tester.pump();
    expect(find.text('Guardar turnos · 1'), findsOneWidget);
    await tester.tap(find.text('12'));
    await tester.pump();
    expect(find.text('Guardar turnos · 0'), findsOneWidget);
    final drag = await tester.startGesture(
      tester.getCenter(find.text('17').first),
    );
    // El sistema puede omitir el evento intermedio.
    await drag.moveTo(tester.getCenter(find.text('19')));
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('Guardar turnos · 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Deshacer selección'));
    await tester.pump();
    expect(find.text('Guardar turnos · 0'), findsOneWidget);
    await tester.tap(find.byTooltip('Rehacer selección'));
    await tester.pump();
    expect(find.text('Guardar turnos · 3'), findsOneWidget);
  });
}
