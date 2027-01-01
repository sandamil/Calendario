import 'dart:convert';

import 'package:calendario2/app/modules/planner/logic.dart';
import 'package:calendario2/app/modules/planner/planner.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Nocturnidad civil, turnos partidos y fin de semana', () {
    final n = Entry(
      DateTime(2027, 3, 27),
      'N',
      'A',
      shift: true,
      start: '21:30',
      end: '06:30',
    );
    expect(n.nightMinutes, 480);
    expect(n.weekend, true);
    expect(
      Entry(
        DateTime(2027, 3, 29),
        'Libre',
        'A',
        shift: true,
        start: '22:00',
        end: '06:00',
      ).nightMinutes,
      0,
    );
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  test('la sincronización no sobrescribe dos cambios independientes', () {
    expect(planAction('a', 'b', 'c', firstDevice: false), PlanAction.conflict);
    expect(planAction(null, 'b', 'c', firstDevice: false), PlanAction.conflict);
    expect(planAction(null, '[]', 'c', firstDevice: true), PlanAction.download);
    expect(planAction('a', 'a', 'c', firstDevice: false), PlanAction.download);
    expect(planAction('a', 'b', 'a', firstDevice: false), PlanAction.upload);
    expect(planAction('a', 'b', 'b', firstDevice: false), PlanAction.same);
  });
  test('horas silenciosas, cumpleaños y duplicados', () {
    final d = DateTime(2027, 5, 4);
    final entry = Entry(d, 'Cita', 'A', start: '10:00');
    final times = reminders(
      [
        entry,
        entry,
        Entry(d, 'Cumpleaños', 'Eventos', holiday: true),
        Entry(d, 'Noche', 'B', start: '23:00'),
      ],
      d,
      summary: false,
    );
    expect(times, [
      DateTime(2027, 5, 4, 9).millisecondsSinceEpoch,
      DateTime(2027, 5, 4, 9, 45).millisecondsSinceEpoch,
    ]);
  });
  test('series y fechas de meses distintos', () {
    expect(
      generateDates(
        DateTime(2028, 2),
        DateTime(2028, 3, 31),
        'último viernes',
        {},
      ).map(iso),
      ['2028-02-25', '2028-03-31'],
    );
    expect(
      generateDates(DateTime(2028, 2, 28), DateTime(2028, 3, 1), 'laborables', {
        '2028-02-29',
      }).length,
      2,
    );
    expect(
      generateDates(DateTime(2028, 1), DateTime(2028, 1, 31), '14', {}).length,
      3,
    );
  });
  test('noches, búsquedas sin tildes y huecos', () {
    final e = Entry(
      DateTime(2027, 1, 1),
      'Médico',
      'Familia',
      shift: true,
      start: '22:00',
      end: '06:00',
    );
    expect(e.minutes, 480);
    expect(e.matches('familia medico'), isTrue);
    expect(e.busy(DateTime(2027, 1, 2, 5), DateTime(2027, 1, 2, 6)), isTrue);
    expect(e.busy(DateTime(2027, 1, 2, 6), DateTime(2027, 1, 2, 7)), isFalse);
  });
  test('validación completa antes de importar', () {
    expect(
      parseRoster('01/02/2027 M 8:00 16:00\n2027-02-02,N,22:00,06:00', 'Casa'),
      hasLength(2),
    );
    expect(
      () => parseRoster('31/02/2027 X 08:00 16:00', 'Casa'),
      throwsFormatException,
    );
    expect(
      () => parseRoster(
        '01/02/2027 M 08:00 16:00\n01/02/2027 M 08:00 16:00',
        'Casa',
      ),
      throwsFormatException,
    );
  });
  test('copia cifrada y rechazo de contraseña errónea', () async {
    const key = 'Prueba aislada con espacios';
    final data = await Vault.seal('nota de ejemplo', key);
    expect(data, isNot(contains('ejemplo')));
    expect(await Vault.open(data, key), 'nota de ejemplo');
    await expectLater(
      Vault.open(data, 'otra clave no válida'),
      throwsA(anything),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
  for (final width in [320.0, 1024.0]) {
    testWidgets('secciones del planificador a $width', (tester) async {
      tester.view.physicalSize = Size(width, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'festivos_cache_es_${DateTime.now().year}_v1': '[]',
      });
      for (var i = 0; i < sections.length; i++) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(i),
            overrides: [
              plannerSource.overrideWithValue(
                (_) async => (
                  payload: jsonEncode([
                    {
                      'kind': 'series',
                      'id': 'sample',
                      'name': 'Entrenamiento',
                      'dates': [iso(DateTime.now())],
                      'created': DateTime.now().toIso8601String(),
                    },
                  ]),
                  notes: <Never>[],
                  shifts: <Never>[],
                ),
              ),
            ],
            child: MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 760),
                  textScaler: TextScaler.linear(width < 500 ? 1.4 : 1),
                ),
                child: Planner(initial: i),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) => w is LinearProgressIndicator && w.value == null,
          ),
          findsNothing,
        );
        expect(find.text('Planificador'), findsOneWidget);
        expect(find.textContaining('No se pudo cargar'), findsNothing);
        if (i == 0 && width == 1024) {
          final event = find.text('Entrenamiento');
          await tester.ensureVisible(event);
          await tester.pumpAndSettle();
          await tester.tap(event);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.text('Editar solo esta fecha'), findsOneWidget);
          expect(find.text('Editar esta y las siguientes'), findsOneWidget);
          await tester.tap(find.text('Cerrar').last);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
