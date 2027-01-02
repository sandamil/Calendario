import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/notas/views/notas_list_view.dart';
import 'package:calendario2/app/modules/notas/views/widgets/task_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _List extends NotasListNotifier {
  _List(this.size);
  final int size;
  @override
  NotasListState build() => NotasListState(
    categorias: [CategoriaNota(nombre: 'Casa', color: 0xff377aea)],
    notas: [
      Task(
        id: 1,
        title: 'Compras',
        isImportant: true,
        categorias: ['Casa', 'Categoría con un nombre muy largo'],
      ),
      Task(id: 2, title: 'Cena', isCompleted: true),
      for (int i = 3; i <= size; i++) Task(id: i, title: 'Nota $i'),
    ],
  );
  @override
  Future<void> reload() async {}
}

void main() {
  Future<void> open(WidgetTester t, int size) async {
    SharedPreferences.setMockInitialValues({'tutoTask': false});
    await MySharedPref.init();
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [notasListProvider.overrideWith(() => _List(size))],
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            theme: size == 2 ? ThemeData.dark() : ThemeData.light(),
            home: MediaQuery(
              data: MediaQueryData(
                disableAnimations: size == 2,
                textScaler: TextScaler.linear(size == 2 ? 1.5 : 1),
              ),
              child: const NotasListView(),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('Combinar filtros y recuperar pendientes y completadas', (
    t,
  ) async {
    await open(t, 2);
    expect(find.text('Completadas'), findsOneWidget);
    await t.tap(find.byTooltip('Solo importantes'));
    await t.pumpAndSettle();
    await t.tap(find.text('Casa').first);
    await t.pumpAndSettle();
    expect(find.text('Cena'), findsNothing);
    await t.enterText(find.byType(TextField), 'cena');
    await t.pumpAndSettle();
    expect(find.text('Sin resultados'), findsOneWidget);
    await t.tap(find.text('Limpiar filtros'));
    await t.pumpAndSettle();
    expect(find.text('Pendientes'), findsOneWidget);
    expect(find.widgetWithText(TaskCard, 'Cena'), findsOneWidget);
    await t.tap(find.byTooltip('Más opciones'));
    await t.pumpAndSettle();
    expect(find.text('Papelera'), findsOneWidget);
  });
  testWidgets('La lista larga construye solo tarjetas cercanas', (t) async {
    await open(t, 150);
    expect(find.byType(TaskCard).evaluate().length, inInclusiveRange(1, 20));
    await t.enterText(find.byType(TextField), 'Cena');
    await t.pumpAndSettle();
    expect(find.text('Pendientes'), findsNothing);
    expect(find.widgetWithText(TaskCard, 'Cena'), findsOneWidget);
    await t.drag(find.byType(TaskCard), const Offset(-240, 0));
    await t.pumpAndSettle();
    expect(find.text('Compartir'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
  });
}
