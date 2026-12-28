import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/notas/views/widgets/task_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNotasNotifier extends NotasListNotifier {
  _FakeNotasNotifier(this._initial);

  final Task _initial;
  int toggleCalls = 0;

  @override
  NotasListState build() => NotasListState(notas: [_initial]);

  @override
  Future<void> toggleCompletada(Task nota) async {
    toggleCalls++;
    nota.isCompleted = !nota.isCompleted;
    state = state.copyWith(notas: [nota]);
  }
}

void main() {
  testWidgets('ubicación muy larga no desborda la tarjeta', (tester) async {
    // Pantalla de 360dp como un móvil real (ScreenUtil escala desde ahí).
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final note = Task(
      id: 1,
      title: 'Nota con ubicación larguísima',
      site:
          'NombreDelEstablecimientoConUnNombreExtremadamenteLargo · '
          'Calle de las Huertas número 123, 46001 Valencia, España, '
          'junto a la parada del autobús de la plaza del Ayuntamiento',
      startTimeMilliseconds: DateTime(2026, 12, 22, 10).millisecondsSinceEpoch,
      endTimeMilliseconds: DateTime(2026, 12, 22, 11).millisecondsSinceEpoch,
      latitude: 39.4699,
      longitude: -0.3763,
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(360, 800),
        builder: (context, _) => MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: ProviderScope(
                child: TaskCard(
                  noteData: note,
                  onTapAction: (_) {},
                  routeToNotas: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'el botón completar de la tarjeta llega al provider y cambia el icono',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final note = Task(
        id: 1,
        title: 'Probar toggle',
        startTimeMilliseconds: DateTime(
          2026,
          12,
          22,
          10,
        ).millisecondsSinceEpoch,
        endTimeMilliseconds: DateTime(2026, 12, 22, 11).millisecondsSinceEpoch,
      );
      final fake = _FakeNotasNotifier(note);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(360, 800),
          builder: (context, _) => MaterialApp(
            home: Scaffold(
              body: ProviderScope(
                overrides: [notasListProvider.overrideWith(() => fake)],
                child: Consumer(
                  builder: (context, ref, _) {
                    final current = ref.watch(notasListProvider).notas.first;
                    return TaskCard(
                      noteData: current,
                      onTapAction: (_) {},
                      routeToNotas: false,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      await tester.tap(find.byTooltip('Marcar como completada'));
      await tester.pump();

      expect(fake.toggleCalls, 1);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.tap(find.byTooltip('Marcar como pendiente'));
      await tester.pump();

      expect(fake.toggleCalls, 2);
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
