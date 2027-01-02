import 'package:calendario2/app/modules/notas/providers/add_nota_provider.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/modules/notas/widgets/category_selector.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/calendar_entry_sheet.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/data/model/turno_type.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:calendario2/app/modules/menu/views/menu_view.dart';
import 'package:calendario2/app/modules/sync/services/spaces.dart';
import 'package:calendario2/app/modules/sync/views/spaces_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Diagnóstico y acceso sin conexión en una pantalla estrecha', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = SpaceStore('u', await SharedPreferences.getInstance());
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: SpacePanel(Spaces('u', {}, {}), store, null)),
    );
    expect(find.text('Acceso sin conexión'), findsOneWidget);
    expect(find.text('Reconstruir caché'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('consulta civil con fechas locales, UTC y registros antiguos', () {
    final items = [CuadranteDay(title: 'Día')];
    final day = DateTime(2028, 2, 29);
    for (final key in [
      day,
      DateTime.utc(2028, 2, 29),
      DateTime(2028, 2, 29, 17),
    ]) {
      expect(getTurnosOfDayFromMap(day, {key: items}), same(items));
      expect(
        getTurnosOfDayFromMap(DateTime(2028, 3, 1), {key: items}),
        isEmpty,
      );
    }
  });
  final family = {
    'id': 'f',
    'kind': 'group',
    'name': 'Familia',
    'people': ['a'],
  };
  final work = {
    'id': 'w',
    'kind': 'group',
    'name': 'Equipo',
    'people': ['b'],
  };
  final ana = {
    'id': 'a',
    'kind': 'person',
    'name': 'Ana',
    'account': 'account-a',
  };
  final audiences = <RowData>[family, work, ana];
  RowData calendar(String name, String id, RowData rights) => {
    'name': name,
    'id': id,
    'rights': rights,
    'level': 3,
    'color': '#559977',
    'legacy': false,
  };
  final personal = calendar('Personal', 'personal', {'a': 1});
  final shared = calendar('Casa', 'familia', {'f': 2, 'a': 1});
  final office = calendar('Trabajo', 'trabajo', {'w': 1});
  test('revocación progresiva de acceso por persona, grupo y vínculo', () {
    final rights = <String, dynamic>{'a': 1, 'f': 2};
    final cal = calendar('Casa', 'familia', rights);
    expect(effective(cal, ana, audiences), 2);
    rights.remove('f');
    expect(effective(cal, ana, audiences), 1);
    rights.remove('a');
    expect(effective(cal, ana, audiences), 0);
    cal['members'] = ['account-a'];
    expect(effective(cal, ana, audiences), 2);
    cal['members'] = [];
    expect(effective(cal, ana, audiences), 0);
  });
  final s = Spaces('u', {
    'calendars': [personal, shared, office],
    'audiences': audiences,
  }, {});
  test('conservar el calendario local y separar calendarios homónimos', () {
    final data = Spaces(
      'u',
      {
        'calendars': [
          {...personal, 'legacy': true},
          calendar('Personal', 'otro', {}),
          {...office, 'level': 1},
        ],
      },
      {'personal'},
    );
    expect(data.hiddenLegacy, 'Personal');
    expect(data.writable.single['id'], 'otro');
    expect(data.showNote('local', 0), isTrue);
    expect(data.showNote('sincronizada', 2), isFalse);
  });
  for (final note in [true, false]) {
    testWidgets(
      'alta unificada, destino y controles de ${note ? 'nota' : 'turno'}',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final writes = <RowData>[];
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activeSpacesProvider.overrideWith((ref) => s),
              spacesProvider.overrideWith((ref) async => s),
              calendarWriterProvider.overrideWithValue((
                op, {
                required params,
              }) async {
                writes.add({'op': op, ...params});
                if (writes.length == 1) throw StateError('offline');
              }),
              cloudEventsProvider.overrideWith((ref) => []),
              turnoTypesProvider.overrideWith(_Types.new),
              categoryLoaderProvider.overrideWithValue(() async => []),
            ],
            child: ScreenUtilInit(
              designSize: const Size(375, 812),
              builder: (_, _) => MaterialApp(
                home: Scaffold(
                  body: Builder(
                    builder: (ctx) => TextButton(
                      onPressed: () => showDialog<void>(
                        context: ctx,
                        builder: (dayContext) => SimpleDialog(
                          children: [
                            TextButton(
                              onPressed: () => openCalendarEntry(
                                dayContext,
                                DateTime(2027, 3, 7),
                                note: note,
                                closeDay: true,
                              ),
                              child: const Text('Abrir formulario'),
                            ),
                          ],
                        ),
                      ),
                      child: const Text('Día'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Día'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Abrir formulario'));
        await tester.pumpAndSettle();
        expect(
          tester.getCenter(find.byTooltip('Cerrar')).dx,
          lessThan(tester.getCenter(find.text('Añadir')).dx),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(CalendarEntrySheet)),
          listen: false,
        );
        if (note) {
          expect(find.text('Repetir'), findsOneWidget);
          container
              .read(addNotaProvider.notifier)
              .setInitialDate(DateTime(2027, 4, 8));
          container.read(addNotaProvider.notifier).setRecurrence('weekly');
          await tester.pumpAndSettle();
          expect(find.text('Cada semana'), findsOneWidget);
          await tester.enterText(
            find.byType(EditableText).first,
            'Texto pendiente',
          );
        } else {
          expect(
            tester
                .widget<FilledButton>(
                  find.widgetWithText(FilledButton, 'Añadir'),
                )
                .onPressed,
            isNull,
          );
          await tester.tap(find.text('Mañana'));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<FilledButton>(
                  find.widgetWithText(FilledButton, 'Añadir'),
                )
                .onPressed,
            isNotNull,
          );
        }
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Cerrar'));
        await tester.pumpAndSettle();
        expect(find.text('¿Descartar los cambios?'), findsOneWidget);
        await tester.tap(find.text('Seguir editando'));
        await tester.pumpAndSettle();
        expect(writes, isEmpty);
        if (note) {
          expect(find.text('Texto pendiente'), findsOneWidget);
        }
        await tester.tap(find.text('Agenda del dispositivo').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Casa').last);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Visible para quienes tienen acceso a Casa'),
          findsOneWidget,
        );
        if (note) expect(find.text('Texto pendiente'), findsOneWidget);
        expect(find.text('Añadir a mis calendarios'), findsNothing);
        expect(writes, isEmpty);
        await tester.tap(find.text('Añadir'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Comprueba la conexión'), findsOneWidget);
        expect(
          writes.single['op'],
          note ? 'save_shared_calendar_note' : 'save_shared_calendar_shift',
        );
        expect(writes.single['p_calendar_id'], 'familia');
        expect(
          writes.single[note ? 'p_note_date' : 'p_shift_date'],
          note ? '2027-04-08' : '2027-03-07',
        );
        expect(writes.single['p_title'], note ? 'Texto pendiente' : 'M');
        if (note) expect(find.text('Texto pendiente'), findsOneWidget);
        await tester.tap(find.text('Añadir'));
        await tester.pumpAndSettle();
        expect(writes, hasLength(2));
        expect(writes.first, writes.last);
        expect(
          container.read(selectedDayProvider),
          note ? DateTime(2027, 4, 8) : DateTime(2027, 3, 7),
        );
        expect(writes.first.containsKey('p_recurrence'), isFalse);
        expect(find.text('Día'), findsOneWidget);
        expect(find.text('Abrir formulario'), findsNothing);
      },
    );
  }
  test('retirar un permiso conserva las demás vías de acceso', () {
    final c = {
      ...shared,
      'members': ['account-a'],
    };
    expect(
      accessSources(c, ana, audiences),
      'Directo · Puede ver\nMiembro anterior · Puede editar\nFamilia · Puede editar',
    );
    c['rights'] = {'f': 1};
    expect(effective(c, ana, audiences), 2);
    c['members'] = [];
    expect(effective(c, ana, audiences), 1);
    c['rights'] = {};
    expect(effective(c, ana, audiences), 0);
    expect(accessSources(c, ana, audiences), isEmpty);
  });
  test('permisos por persona y grupo', () {
    expect(effective(personal, ana, audiences), 1);
    expect(effective(shared, ana, audiences), 2);
    expect(effective(office, ana, audiences), 0);
    expect(effective(personal, family, audiences), 0);
    expect(effective(shared, ana, [ana, work]), 1);
  });
  test('ocultar afecta solo a mi cuenta y conserva el permiso', () async {
    SharedPreferences.setMockInitialValues({});
    await s.visible('familia', false);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('hidden_spaces_u'), ['familia']);
    expect(prefs.getStringList('hidden_spaces_v'), isNull);
    expect(effective(shared, ana, audiences), 2);
  });
  testWidgets('Menú agrupado a 320 px con texto grande', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.6)),
          child: MenuView(),
        ),
      ),
    );
    for (final label in [
      'Organización',
      'Turnos y horas',
      'Cuenta y ayuda',
      'Ayuda',
    ]) {
      final item = find.text(label);
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      expect(item.hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
  for (final scale in [1.0, 1.5]) {
    testWidgets('Accesos del menú con escala $scale', (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const MenuView(),
          ),
        ),
      );
      expect(find.text('Mis calendarios').hitTestable(), findsOneWidget);
      if (scale > 1) await tester.ensureVisible(find.text('Ayuda'));
      await tester.pumpAndSettle();
      expect(find.text('Ayuda').hitTestable(), findsOneWidget);
    });
  }
  testWidgets('Calendarios en oscuro con texto grande y movimiento reducido', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = Spaces('u', {
      'calendars': [
        personal,
        {...office, 'level': 1},
      ],
      'audiences': audiences,
    }, {});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spacesProvider.overrideWith((ref) async => data),
          activeSpacesProvider.overrideWith((ref) => data),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const MediaQuery(
            data: MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(body: SpacesView(SizedBox())),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personas y grupos'));
    await tester.pumpAndSettle();
    expect(find.text('Invitar persona'), findsOneWidget);
    await tester.tap(find.text('Calendarios'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Trabajo'),
      170,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Compartidos conmigo'), findsOneWidget);
    await tester.tap(find.text('Trabajo'));
    await tester.pumpAndSettle();
    expect(find.text('Gestionar acceso'), findsNothing);
    expect(find.text('Mostrar en mi agenda'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Personas y permisos en pantalla estrecha', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spacesProvider.overrideWith((ref) async => s),
          activeSpacesProvider.overrideWith((ref) => s),
        ],
        child: const MaterialApp(home: Scaffold(body: SpacesView(SizedBox()))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personas y grupos'));
    await tester.pumpAndSettle();
    expect(find.text('Invitar persona'), findsOneWidget);
    await tester.tap(find.text('Calendarios'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Personal'));
    await tester.tap(find.text('Personal'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Gestionar acceso'));
    await tester.pumpAndSettle();
    expect(find.text('Gestionar acceso'), findsOneWidget);
  });
  testWidgets('vista previa de Ana y calendario de solo lectura', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          spacesProvider.overrideWith((ref) async => s),
          activeSpacesProvider.overrideWith((ref) => s),
        ],
        child: const MaterialApp(home: Scaffold(body: SpacesView(SizedBox()))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trabajo'), findsOneWidget);
    await tester.tap(find.text('Ver como yo'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Ver como Ana').last);
    await tester.pumpAndSettle();
    expect(find.text('Trabajo'), findsNothing);
    expect(find.text('Casa'), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);
    expect(find.text('Nuevo calendario'), findsNothing);
  });
  testWidgets('lector sin acciones de escritura', (tester) async {
    final e = CloudEvent(
      {...office, 'level': 1},
      {
        'shift_date': '2027-01-03',
        'start_hour': '08:00',
        'title': 'Turno prueba',
      },
      false,
    );
    await tester.pumpWidget(
      MaterialApp(home: EventForm(DateTime(2027, 1, 3), e)),
    );
    expect(find.text('Solo lectura'), findsOneWidget);
    expect(find.text('Guardar'), findsNothing);
    expect(find.text('Eliminar'), findsNothing);
  });
}

class _Types extends TurnoTypesNotifier {
  @override
  Future<List<TurnoType>> build() async => [
    TurnoType(
      id: 1,
      title: 'M',
      description: 'Mañana',
      startHour: '08:00',
      endHour: '16:00',
      color: '#abcdef',
    ),
  ];
}
