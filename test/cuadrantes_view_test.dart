import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/modules/crearCuadrante/views/cuadrante_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

List<CuadranteDay> sample() => [
  CuadranteDay(
    cuadranteName: 'Turnos sueltos',
    dateTime: DateTime(2027, 5),
    title: 'G',
    color: 'invalid',
  ),
  for (int i = 10; i > 0; i--)
    CuadranteDay(
      cuadranteName: 'Hospital',
      title: i == 10 ? 'T' : 'M',
      dateTime: DateTime(2027, 2, i),
      description: i == 10 ? 'Tarde' : 'Mañana',
      startHour: i == 10 ? '14:00' : '06:00',
      endHour: i == 10 ? '22:00' : '14:00',
      color: '#1070df',
    ),
];

void main() {
  test('La secuencia conserva las fechas, el color y los datos originales', () {
    final data = sample(), groups = RosterSummary.group(data);
    expect(groups.first.dates, '1 feb – 10 feb 2027');
    expect(groups.last.manual, isTrue);
    expect(groups.first.total, 10);
    expect(groups.first.sample, hasLength(8));
    expect(groups.first.sample.first.color, const Color(0xff1070df));
    expect(groups.first.counts.values, [9, 1]);
    expect(data.first.title, 'G');
    expect(data[1].dateTime!.day, 10);
  });
  for (final dark in [false, true]) {
    testWidgets('Cuadrantes y borrado cancelado, oscuro $dark', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            rosterSummariesProvider.overrideWith(
              (_) async => RosterSummary.group(sample()),
            ),
          ],
          child: MaterialApp(
            theme: dark ? ThemeData.dark() : ThemeData.light(),
            home: MediaQuery(
              data: MediaQueryData(
                disableAnimations: dark,
                textScaler: TextScaler.linear(dark ? 1.5 : 1),
              ),
              child: const CrearCuadranteView(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      expect(find.text('Reconocer cuadrante'), findsOneWidget);
      expect(find.text('+2'), findsOneWidget);
      await tap(find.text('Hospital'));
      expect(find.text('06:00 – 14:00'), findsOneWidget);
      await tap(find.byTooltip('Opciones de Hospital'));
      await tap(find.text('Eliminar cuadrante…'));
      expect(find.text('¿Eliminar «Hospital»?'), findsOneWidget);
      await tap(find.text('Cancelar'));
      await tap(find.byTooltip('Opciones de cuadrantes'));
      await tap(find.text('Eliminar todos…'));
      await tap(find.text('Cancelar'));
      expect(find.text('Hospital'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('Sin datos se puede crear o importar sin ofrecer borrado', (
    t,
  ) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [rosterSummariesProvider.overrideWith((_) async => [])],
        child: const MaterialApp(home: CrearCuadranteView()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Aún no tienes cuadrantes'), findsOneWidget);
    await t.tap(find.byTooltip('Opciones de cuadrantes'));
    await t.pumpAndSettle();
    expect(find.text('Eliminar todos…'), findsNothing);
  });
}
