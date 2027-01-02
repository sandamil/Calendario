import 'package:calendario2/app/modules/crearCuadrante/views/add_cuadrante_view.dart';
import 'package:calendario2/app/modules/crearCuadrante/providers/crear_cuadrante_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:calendario2/app/data/model/turno_type.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Draft extends CrearCuadranteNotifier {
  _Draft(this.edit);
  final bool edit;
  @override
  CrearCuadranteState build() {
    final types = [
      TurnoType(title: 'M', description: 'Mañana', color: 'ff4885df'),
      TurnoType(title: 'N', description: 'Noche', color: 'ff7654c6'),
    ];
    return CrearCuadranteState(
      inicialDate: DateTime(2027, 3, 1),
      endDate: DateTime(2027, 5, 1),
      cuadranteName: edit ? 'Hospital' : '',
      list: edit ? [...types] : [],
      turnoType: types,
      cuadranteLoading: false,
    );
  }
}

void main() {
  for (final edit in [false, true]) {
    testWidgets(
      edit
          ? 'Editar y confirmar copia con texto grande'
          : 'Crear y revisar ciclo',
      (t) async {
        SharedPreferences.setMockInitialValues({'tutoCuadrante': false});
        await MySharedPref.init();
        t.view.physicalSize = const Size(320, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final c = ProviderContainer(
          overrides: [crearCuadranteProvider.overrideWith(() => _Draft(edit))],
        );
        addTearDown(c.dispose);
        await t.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: MaterialApp(
              theme: edit ? ThemeData.dark() : ThemeData.light(),
              home: MediaQuery(
                data: MediaQueryData(
                  disableAnimations: edit,
                  textScaler: TextScaler.linear(edit ? 1.4 : 1),
                ),
                child: const AddCuadranteView(),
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

        int count() => c.read(crearCuadranteProvider).list.length;
        final n = count();
        await tap(find.byTooltip('Mañana'));
        expect(count(), n + 1);
        await tap(find.byTooltip('Día 1 del ciclo'));
        await tap(find.text('Duplicar día'));
        expect(count(), n + 2);
        await tap(find.byTooltip('Deshacer'));
        expect(count(), n + 1);
        await tap(find.byTooltip('Rehacer'));
        expect(count(), n + 2);
        await tap(find.byTooltip('Semana siguiente'));
        expect(find.textContaining('8 mar 2027'), findsOneWidget);
        if (edit) {
          await t.enterText(find.byType(TextField), 'Copia');
          await t.pumpAndSettle();
          await tap(find.byTooltip('Guardar copia'));
          expect(find.text('¿Crear una copia?'), findsOneWidget);
          await tap(find.text('Cancelar'));
        }
        await tap(find.byTooltip('Cerrar'));
        await tap(find.text('Cancelar'));
        expect(count(), n + 2);
      },
    );
  }
}
