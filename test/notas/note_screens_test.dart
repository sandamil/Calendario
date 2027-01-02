import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/app/data/local/note_actions.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/providers/add_nota_provider.dart';
import 'package:calendario2/app/modules/notas/providers/edit_nota_provider.dart';
import 'package:calendario2/app/modules/notas/views/AddNotas/views/add_notas_view.dart';
import 'package:calendario2/app/modules/notas/views/EditNotas/views/edit_notas_view.dart';
import 'package:calendario2/app/modules/notas/views/NotasView/views/notas_view.dart';
import 'package:calendario2/app/modules/notas/widgets/category_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final day = DateTime(2027, 3, 28);
final sample = Task(
  id: 8,
  title: 'Consulta',
  notes: 'Traer informe',
  site: 'Centro',
  categorias: ['Casa'],
  recurrence: 'weekly',
  startTimeMilliseconds: day.millisecondsSinceEpoch,
  endTimeMilliseconds: day.millisecondsSinceEpoch,
);

class _Add extends AddNotaNotifier {
  int saves = 0;
  @override
  Future<bool> saveNota({int? id}) async {
    saves++;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return true;
  }
}

class _Edit extends EditNotaNotifier {
  String? saved;
  @override
  Future<void> load(int id) async {
    title.text = sample.title!;
    state = state.copyWith(
      loading: false,
      currentNote: sample,
      startTime: day,
      endTime: day,
    );
  }

  @override
  Future<List<NoteChange>> editNote(Task oldNote) async {
    saved = title.text;
    return [];
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('es'));
  Future<(_Add, _Edit)> open(
    WidgetTester t,
    String route, {
    bool large = false,
  }) async {
    SharedPreferences.setMockInitialValues({'tutoAddTask': false});
    await MySharedPref.init();
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final add = _Add(), edit = _Edit();
    final router = GoRouter(
      initialLocation: '/notas',
      routes: [
        GoRoute(
          path: '/notas',
          builder: (_, _) => const Scaffold(body: Text('Lista')),
        ),
        GoRoute(
          path: '/new',
          builder: (_, _) => AddNotasView(routeArguments: day),
        ),
        GoRoute(
          path: '/detail',
          builder: (_, _) => NotasView(routeArguments: {'noteData': sample}),
        ),
        GoRoute(
          path: '/edit-notas',
          builder: (_, state) => EditNotasView(routeArguments: state.extra),
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          categoryLoaderProvider.overrideWithValue(
            () async => [CategoriaNota(nombre: 'Casa', color: 0xff299665)],
          ),
          addNotaProvider.overrideWith(() => add),
          editNotaProvider.overrideWith(() => edit),
        ],
        child: ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp.router(
            routerConfig: router,
            theme: large ? ThemeData.dark() : ThemeData.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(large ? 1.5 : 1),
                disableAnimations: large,
              ),
              child: child!,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    router.push(route);
    await t.pumpAndSettle();
    return (add, edit);
  }

  testWidgets('Crear a medianoche, mantener el borrador y guardar una vez', (
    t,
  ) async {
    final (add, _) = await open(t, '/new', large: true);
    expect(add.state.startTime, day);
    expect(find.text('00:00'), findsNWidgets(2));
    await t.enterText(find.byType(TextField).first, 'Turno');
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Cerrar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Seguir editando'));
    await t.pumpAndSettle();
    expect(find.text('Turno'), findsOneWidget);
    await t.tap(find.byTooltip('Guardar nota'));
    await t.tap(find.byTooltip('Guardar nota'));
    await t.pumpAndSettle();
    expect(add.saves, 1);
    expect(find.text('Lista'), findsOneWidget);
  });
  testWidgets('Descartar con el botón atrás limpia el borrador', (t) async {
    final (add, _) = await open(t, '/new');
    await t.enterText(find.byType(TextField).first, 'Temporal');
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Descartar'));
    await t.pumpAndSettle();
    expect(find.text('Lista'), findsOneWidget);
    expect(add.title.text, isEmpty);
  });
  testWidgets('Ver, cancelar borrado y editar la nota correcta', (t) async {
    final (_, edit) = await open(t, '/detail');
    expect(find.text('Casa'), findsOneWidget);
    await t.tap(find.byTooltip('Más opciones'));
    await t.pumpAndSettle();
    await t.tap(find.text('Eliminar nota'));
    await t.pumpAndSettle();
    await t.tap(find.text('CANCELAR'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Editar nota'));
    await t.pumpAndSettle();
    expect(find.text('Consulta'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Cambio');
    await t.tap(find.byTooltip('Guardar nota'));
    await t.pumpAndSettle();
    expect(edit.saved, 'Cambio');
    expect(find.text('Lista'), findsOneWidget);
  });
}
