import 'dart:io';

import 'package:calendario2/app/data/local/taskDatabase.dart';
import 'package:calendario2/app/data/model/taskModel.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/notas/views/widgets/category_filter_row.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late NotasDB db;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('categorias-');
    db = NotasDB.forTesting(
      factory: databaseFactoryFfi,
      path: '${directory.path}/notes.db',
    );
  });

  tearDown(() async {
    await db.close();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  Task nota(String title, {List<String> categorias = const []}) => Task(
    title: title,
    startTimeMilliseconds: DateTime(2026, 12, 22, 10).millisecondsSinceEpoch,
    endTimeMilliseconds: DateTime(2026, 12, 22, 11).millisecondsSinceEpoch,
    categorias: categorias,
  );

  group('categorías en BD', () {
    test('crear y listar conserva color y orden', () async {
      await db.crearCategoria('Trabajo', 0xFF2196F3);
      await db.crearCategoria('Casa', 0xFF4CAF50);

      final categorias = await db.getCategorias();
      expect(categorias.map((c) => c.nombre), ['Casa', 'Trabajo']);
      expect(categorias.last.color, 0xFF2196F3);
    });

    test('crear una existente no la duplica', () async {
      await db.crearCategoria('Trabajo', 0xFF2196F3);
      await db.crearCategoria('Trabajo', 0xFFF44336);

      final categorias = await db.getCategorias();
      expect(categorias.where((c) => c.nombre == 'Trabajo'), hasLength(1));
    });

    test('renombrar actualiza las notas sin tocar su contenido', () async {
      await db.crearCategoria('Trabajo', 0xFF2196F3);
      final id = await db.insertNotas(
        nota('Reunión', categorias: ['Trabajo', 'Casa']),
      );

      await db.renombrarCategoria('Trabajo', 'Oficina', color: 0xFFF44336);

      final guardada = await db.select(id);
      expect(guardada.categorias, ['Oficina', 'Casa']);
      expect(guardada.title, 'Reunión');

      final categorias = await db.getCategorias();
      final oficina = categorias.firstWhere((c) => c.nombre == 'Oficina');
      expect(oficina.color, 0xFFF44336);
    });

    test('eliminar la categoría no elimina las notas', () async {
      await db.crearCategoria('Trabajo', 0xFF2196F3);
      final id = await db.insertNotas(nota('Reunión', categorias: ['Trabajo']));

      await db.eliminarCategoria('Trabajo');

      final guardada = await db.select(id);
      expect(guardada.title, 'Reunión');
      expect(guardada.categorias, isEmpty);
      expect(await db.getCategorias(), isEmpty);
    });

    test('asegurarCategoriaImportacion es idempotente', () async {
      final primera = await db.asegurarCategoriaImportacion();
      final segunda = await db.asegurarCategoriaImportacion();
      expect(primera, 'Importación');
      expect(segunda, primera);

      final categorias = await db.getCategorias();
      expect(categorias.where((c) => c.nombre == 'Importación'), hasLength(1));
    });

    test(
      'getNotesFromDB lee isCompleted, recurrencia, coords y categorías',
      () async {
        // Regresión: la lista de columnas omitía estos campos y los
        // listados siempre los veían vacíos (botón completar no funcionaba).
        await db.insertNotas(
          nota('Completa', categorias: ['Trabajo'])
            ..isCompleted = true
            ..recurrence = 'weekly'
            ..latitude = 40.4168
            ..longitude = -3.7038,
        );

        final notas = await db.getNotesFromDB();
        expect(notas, hasLength(1));
        expect(notas.single.isCompleted, isTrue);
        expect(notas.single.recurrence, 'weekly');
        expect(notas.single.latitude, 40.4168);
        expect(notas.single.longitude, -3.7038);
        expect(notas.single.categorias, ['Trabajo']);
      },
    );

    test('el orden manual guardado se respeta al listar', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await db.crearCategoria('Casa', 0xFF4CAF50);
      await db.crearCategoria('Trabajo', 0xFF2196F3);
      await db.crearCategoria('Ocio', 0xFFF44336);
      await db.setCategoriasOrden(['Ocio', 'Trabajo', 'Casa']);

      final categorias = await db.getCategorias();
      expect(categorias.map((c) => c.nombre), ['Ocio', 'Trabajo', 'Casa']);
    });

    test('reordenar no modifica notas ni asignaciones', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await db.crearCategoria('Casa', 0xFF4CAF50);
      await db.crearCategoria('Trabajo', 0xFF2196F3);
      final id = await db.insertNotas(nota('Reunión', categorias: ['Trabajo']));

      await db.setCategoriasOrden(['Trabajo', 'Casa']);

      final guardada = await db.select(id);
      expect(guardada.categorias, ['Trabajo']);
      expect(guardada.title, 'Reunión');
    });

    test(
      'la referencia al evento del sistema persiste y se lee en listados',
      () async {
        await db.insertNotas(
          nota('Importada')
            ..systemCalendarEventId = '12345'
            ..systemCalendarId = 7
            ..categorias = ['Importación'],
        );

        final notas = await db.getNotesFromDB();
        expect(notas.single.systemCalendarEventId, '12345');
        expect(notas.single.systemCalendarId, 7);
        expect(notas.single.categorias, ['Importación']);
      },
    );

    test('notas antiguas sin categorías siguen funcionando', () async {
      final id = await db.insertNotas(nota('Sin categorías'));
      final guardada = await db.select(id);
      expect(guardada.categorias, isEmpty);
      expect(guardada.isCompleted, isFalse);
    });
  });

  group('decodeCategorias (compatibilidad)', () {
    test('acepta null, vacío, JSON y texto plano antiguo', () {
      expect(decodeCategorias(null), isEmpty);
      expect(decodeCategorias(''), isEmpty);
      expect(decodeCategorias('[]'), isEmpty);
      expect(decodeCategorias('["Trabajo", "Casa"]'), ['Trabajo', 'Casa']);
      expect(decodeCategorias('Trabajo'), ['Trabajo']);
      expect(decodeCategorias('Trabajo, Casa'), ['Trabajo', 'Casa']);
      expect(decodeCategorias(['A', 'B']), ['A', 'B']);
    });
  });

  group('reordenar nombres (helper de la lista horizontal)', () {
    test('mover adelante y atrás sigue el convenio de ReorderableListView', () {
      expect(reorderCategoryNames(['A', 'B', 'C'], 0, 2), ['B', 'A', 'C']);
      expect(reorderCategoryNames(['A', 'B', 'C'], 2, 0), ['C', 'A', 'B']);
      expect(reorderCategoryNames(['A', 'B', 'C'], 1, 3), ['A', 'C', 'B']);
      expect(reorderCategoryNames(['A'], 0, 1), ['A']);
    });
  });

  group('filtro por categoría combinado con importantes', () {
    var _orden = 0;
    Task t(
      String title, {
      bool important = false,
      List<String> cats = const [],
    }) {
      // Fechas decrecientes para que el orden esperado sea determinista
      // (la lista ordena por próxima ocurrencia, más reciente primero).
      final start =
          DateTime(2026, 12, 22, 10).millisecondsSinceEpoch -
          (_orden++) * 3600000;
      return Task(
        title: title,
        isImportant: important,
        categorias: cats,
        startTimeMilliseconds: start,
      );
    }

    final notas = [
      t('A', important: true, cats: ['Trabajo']),
      t('B', cats: ['Trabajo']),
      t('C', important: true),
      t('D', cats: ['Casa']),
    ];

    List<String> titulos(NotasListState state) =>
        state.notasFiltradas.map((n) => n.title!).toList();

    test('sin filtros devuelve todas', () {
      expect(titulos(NotasListState(notas: notas)), ['A', 'B', 'C', 'D']);
    });

    test('solo categoría', () {
      final state = NotasListState(notas: notas, categoriaFiltro: 'Trabajo');
      expect(titulos(state), ['A', 'B']);
    });

    test('solo sin categoría', () {
      final state = NotasListState(notas: notas, categoriaFiltro: '');
      expect(titulos(state), ['C']);
    });

    test('categoría + importantes a la vez', () {
      final state = NotasListState(
        notas: notas,
        categoriaFiltro: 'Trabajo',
        soloImportantes: true,
      );
      expect(titulos(state), ['A']);
    });

    test('sin categoría + importantes a la vez', () {
      final state = NotasListState(
        notas: notas,
        categoriaFiltro: '',
        soloImportantes: true,
      );
      expect(titulos(state), ['C']);
    });
  });
}
