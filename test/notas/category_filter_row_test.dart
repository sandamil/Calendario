import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/notas/views/widgets/category_filter_row.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNotifier extends NotasListNotifier {
  _FakeNotifier(this._initial);

  final List<CategoriaNota> _initial;

  @override
  NotasListState build() => NotasListState(categorias: _initial);

  @override
  Future<void> reload() async {
    final prefs = await SharedPreferences.getInstance();
    final orden = prefs.getStringList('categorias_orden_v1') ?? const [];
    final indice = {for (var i = 0; i < orden.length; i++) orden[i]: i};
    final categorias = List<CategoriaNota>.from(state.categorias)
      ..sort((a, b) {
        final ia = indice[a.nombre] ?? 1 << 30;
        final ib = indice[b.nombre] ?? 1 << 30;
        return ia != ib ? ia.compareTo(ib) : a.nombre.compareTo(b.nombre);
      });
    state = state.copyWith(categorias: categorias);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'pulsación larga arrastra una categoría sobre otra y guarda el orden',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final fake = _FakeNotifier(const [
        CategoriaNota(nombre: 'Trabajo', color: 0xFF2196F3),
        CategoriaNota(nombre: 'Casa', color: 0xFF4CAF50),
        CategoriaNota(nombre: 'Ocio', color: 0xFFF44336),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [notasListProvider.overrideWith(() => fake)],
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) =>
                const MaterialApp(home: Scaffold(body: CategoryFilterRow())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final trabajoCenter = tester.getCenter(find.text('Trabajo'));
      final casaCenter = tester.getCenter(find.text('Casa'));
      expect(trabajoCenter.dx, lessThan(casaCenter.dx));

      // Pulsación larga sobre «Trabajo» y arrastre hasta «Casa».
      final gesture = await tester.startGesture(trabajoCenter);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      await gesture.moveBy(casaCenter - trabajoCenter);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      // El orden guardado refleja el movimiento.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('categorias_orden_v1'), [
        'Casa',
        'Trabajo',
        'Ocio',
      ]);
      expect(fake.state.categorias.map((c) => c.nombre), [
        'Casa',
        'Trabajo',
        'Ocio',
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('el desplazamiento horizontal sin pulsar no reordena', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = _FakeNotifier(const [
      CategoriaNota(nombre: 'Trabajo', color: 0xFF2196F3),
      CategoriaNota(nombre: 'Casa', color: 0xFF4CAF50),
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [notasListProvider.overrideWith(() => fake)],
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) =>
              const MaterialApp(home: Scaffold(body: CategoryFilterRow())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Arrastre horizontal inmediato (scroll), sin pulsación larga.
    await tester.drag(find.text('Trabajo'), const Offset(-120, 0));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('categorias_orden_v1'), isNull);
    expect(tester.takeException(), isNull);
  });
}
