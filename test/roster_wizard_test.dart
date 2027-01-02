import 'package:calendario2/app/modules/roster/photo.dart';
import 'package:calendario2/app/modules/roster/grid.dart';
import 'package:image/image.dart' as img;
import 'package:calendario2/app/modules/roster/wizard.dart';
import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/data/model/turno_type.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Store implements CalendarioDB {
  final data = <CuadranteDay>[];
  @override
  Future<List<TurnoType>> getTypeModels() async => [
    for (final (i, code) in ['M', 'T'].indexed)
      TurnoType(
        id: i + 1,
        title: code,
        description: code,
        startHour: '08:00',
        endHour: '16:00',
        color: 'abcdef',
      ),
  ];
  @override
  Future<List<CuadranteDay>> getCuadranteList() async => [...data];
  @override
  Future<List<int>> addCuadranteItems(
    List<CuadranteDay> items, {
    bool requireEmptyDays = false,
  }) async {
    expect(requireEmptyDays, isTrue);
    data.addAll(items);
    return List.generate(items.length, (i) => 100 + i);
  }

  @override
  Future<void> undoAddedItems(List<CuadranteDay> items, List<int> ids) async {
    expect(ids.length, data.length);
    data.clear();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  setUpAll(() => initializeDateFormatting('es'));
  testWidgets(
    'Ajusta cuadrícula sin mutar la plantilla y selecciona por toque',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final bytes = img.encodeJpg(img.Image(width: 480, height: 240));
      final initial = {
        'left': 0,
        'top': 0,
        'right': 1000,
        'bottom': 1000,
        'rows': 3,
        'days': 30,
        'row': 0,
        'first': 1,
      };
      await tester.pumpWidget(MaterialApp(home: GridReview(bytes, initial)));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(Image));
      await tester.tapAt(rect.bottomCenter - const Offset(0, 12));
      await tester.pumpAndSettle();
      expect(find.text('Fila elegida · 3'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.remove).first);
      await tester.pumpAndSettle();
      expect(find.text('Columnas de días · 29'), findsOneWidget);
      expect(initial['days'], 30);
      expect(initial['row'], 0);
    },
  );
  testWidgets('Arrastra las cuatro esquinas desde fuera de la foto en móvil', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bytes = img.encodeJpg(img.Image(width: 400, height: 200));
    await tester.pumpWidget(MaterialApp(home: CropRoster(bytes)));
    await tester.pumpAndSettle();
    final right = find.byIcon(Icons.adjust).at(1);
    final start = tester.getCenter(right);
    await tester.tap(right);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mover izquierda un píxel'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(right).dx, lessThan(start.dx));
    await tester.tap(find.byTooltip('Mover derecha un píxel'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(right), start);
    for (var turn = 0; turn < 2; turn++) {
      for (var i = 0; i < 4; i++) {
        final handle = find.byIcon(Icons.adjust).at(i);
        final before = tester.getCenter(handle);
        final outward = Offset(i == 1 || i == 2 ? 1 : -1, i < 2 ? -1 : 1);
        await tester.dragFrom(before + outward * 12, outward * -36);
        await tester.pump();
        final shift = tester.getCenter(handle) - before;
        expect(shift.dx * outward.dx, lessThan(-10));
        expect(shift.dy * outward.dy, lessThan(-10));
      }
      await tester.tap(find.byTooltip('Girar'));
      await tester.pumpAndSettle();
    }
  });
  testWidgets(
    'Vista previa, cancelar, importar y deshacer en pantalla estrecha',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final db = Store();
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [rosterDatabase.overrideWithValue(db)],
          child: const MaterialApp(home: RosterWizard()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'M T M T M T');
      Future<void> press(String text) async {
        final btn = find.text(text);
        if (btn.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            btn,
            220,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(btn);
        await tester.pumpAndSettle();
        await tester.tap(btn);
        await tester.pumpAndSettle();
      }

      await press('Analizar secuencia');
      final firstDay = DateTime.now();
      await press('${firstDay.day}/${firstDay.month}\nM');
      await press('Falta un día · insertar hueco aquí');
      expect(find.text('${firstDay.day}/${firstDay.month}\n?'), findsOneWidget);
      await press('Deshacer corrección');
      await tester.scrollUntilVisible(
        find.text('Posible ciclo de 2 días'),
        130,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Posible ciclo de 2 días'), findsOneWidget);
      final field = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.labelText == 'Empresa o plantilla local (opcional)',
      );
      await tester.scrollUntilVisible(
        field,
        130,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(field, 'Fábrica');
      await press('Guardar plantilla');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('roster.templates.v1.local'), contains('Fábrica'));
      expect(db.data, isEmpty);
      await tester.pump(const Duration(seconds: 5));
      await press('Comparar y revisar importación');
      await press('Cancelar');
      expect(db.data, isEmpty);
      await press('Comparar y revisar importación');
      await press('Importar');
      expect(db.data.length, 6);
      await press('Deshacer importación');
      expect(db.data, isEmpty);
    },
  );
}
