import 'package:calendario2/app/modules/sync/services/spaces.dart';
import 'package:calendario2/app/modules/sync/views/spaces_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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
  testWidgets('el selector de nota abre el calendario elegido', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [activeSpacesProvider.overrideWith((ref) => s)],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (ctx, ref, _) => TextButton(
                onPressed: () => chooseDestination(
                  ctx,
                  ref,
                  DateTime(2027, 3, 7),
                  true,
                  () async {},
                ),
                child: const Text('Crear'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();
    expect(find.text('Agenda del dispositivo'), findsOneWidget);
    await tester.tap(find.text('Casa'));
    await tester.pumpAndSettle();
    expect(find.text('Ubicación'), findsOneWidget);
    expect(
      find.textContaining('Visible para quienes tienen acceso a Casa'),
      findsOneWidget,
    );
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
      MaterialApp(home: EventForm(DateTime(2027, 1, 3), e, [])),
    );
    expect(find.text('Solo lectura'), findsOneWidget);
    expect(find.text('Guardar'), findsNothing);
    expect(find.text('Eliminar'), findsNothing);
  });
}
