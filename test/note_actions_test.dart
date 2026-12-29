import 'package:calendario2/app/modules/notas/services/recurrence_service.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/data/local/note_actions.dart';

import 'dart:io';

import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late CalendarioDB calendar;
  late NotasDB notes;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp(
      'calendario-sync-outbox-',
    );
    calendar = CalendarioDB.forTesting(
      factory: databaseFactoryFfi,
      path: '${directory.path}/calendar.db',
    );
    notes = NotasDB.forTesting(
      factory: databaseFactoryFfi,
      path: '${directory.path}/notes.db',
    );
  });

  tearDown(() async {
    await calendar.closeDb();
    await notes.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  Future<Task> add(String title) async {
    final id = await notes.insertNotas(
      Task(
        title: title,
        notes: 'Descripción',
        categorias: ['Uno'],
        recurrence: 'weekly',
        isAlarmaCreated: true,
        alarmaTimestamp: 1900000000000,
      ),
    );
    return notes.select(id);
  }

  test('consulta solo días adyacentes al cambiar de año', () async {
    for (var i = -2; i <= 2; i++) {
      await calendar.addCuadranteItem(
        CuadranteDay(
          cuadranteName: 'Turnos sueltos',
          title: 'M',
          description: 'Día',
          startHour: '08:00',
          endHour: '16:00',
          color: '#ffffff',
          dateTime: DateTime(2027, 1, 1 + i),
        ),
      );
    }
    expect(
      (await calendar.shiftsAround(DateTime(2027, 1, 1)))
          .map((d) => d.dateTime!.day),
      [31, 1, 2],
    );
  });
  test(
    'deshacer un turno conserva la identidad y no permite repetir',
    () async {
      await calendar.addCuadranteItem(
        CuadranteDay(
          cuadranteName: 'Casa',
          title: 'M',
          description: 'Día',
          startHour: '08:00',
          endHour: '16:00',
          color: '#ffffff',
          dateTime: DateTime(2027, 3, 4),
        ),
      );
      final day = (await calendar.getCuadranteList()).single;
      final edited = CuadranteDay.fromMap(day.toMap())..title = 'T';
      await calendar.updateItem(edited, expected: day);
      await expectLater(
        calendar.updateItem(edited, expected: day),
        throwsStateError,
      );
      await calendar.updateItem(day, expected: edited);
      final token = await calendar.removeWithUndo(day);
      expect(await calendar.getCuadranteList(), isEmpty);
      await calendar.undoRemovedShift(token);
      expect((await calendar.getCuadranteList()).single.toMap(), day.toMap());
      await expectLater(calendar.undoRemovedShift(token), throwsStateError);
    },
  );
  test(
    'una fecha de serie larga persiste, se restaura y se purga por cuenta',
    () async {
      await notes.insertNotas(
        Task(
          title: 'Serie',
          recurrence: 'daily',
          startTimeMilliseconds: DateTime(2001, 1, 1, 9).millisecondsSinceEpoch,
        ),
      );
      Future<List<Task>> dates() async => RecurrenceService.expandAll(
        await notes.getNotesFromDB(),
        DateTime(2027, 3, 1),
        DateTime(2027, 3, 3),
      );
      final date = (await dates()).first;
      await notes.editOccurrence(date, 'Uno', 'Contenido');
      await expectLater(
        notes.editOccurrence(date, 'Otro', ''),
        throwsStateError,
      );
      await notes.close();
      expect((await dates()).map((n) => n.title), ['Uno', 'Serie']);
      final token = await notes.moveToBin((await dates()).first, 'a');
      expect(await notes.exportBin('a'), contains('Contenido'));
      await notes.restoreLocal(token, 'a');
      expect((await dates()).first.title, 'Uno');
      final last = await notes.moveToBin((await dates()).first, 'a');
      await notes.purgeBin('b', [last]);
      expect(await notes.binItems('a'), hasLength(1));
      await notes.purgeBin('a', [last]);
      expect(await notes.binItems('a'), isEmpty);
    },
  );
  test('rechaza una edición posterior y un segundo borrado', () async {
    final a = await add('Inicial');
    await notes.editBatch([a], important: true);
    await expectLater(notes.moveToBin(a, 'a'), throwsStateError);
    expect(await notes.binItems('a'), isEmpty);
    final b = await notes.select(a.id!);
    await notes.moveToBin(b, 'a');
    await expectLater(notes.moveToBin(b, 'a'), throwsStateError);
    expect(await notes.binItems('a'), hasLength(1));
  });
  test('no retirar turnos vigentes ni alarmas de notas', () {
    expect(obsoleteShiftAlarm('turno:5', -5, {5}), isFalse);
    expect(obsoleteShiftAlarm('nota:5', 5, {}), isFalse);
    expect(obsoleteShiftAlarm('turno:5', -5, {}), isTrue);
  });
  test('papelera persistente aislada y restauración independiente', () async {
    final a = await add('Casa');
    final key = await notes.moveToBin(a, 'a');
    await notes.close();
    expect(await notes.binItems('b'), isEmpty);
    await expectLater(notes.restoreLocal(key, 'b'), throwsStateError);
    expect((await notes.binItems('a')).single.title, 'Casa');
    final b = await add('Nueva');
    final id = await notes.restoreLocal(key, 'a');
    final restored = await notes.select(id);
    expect(restored.title, 'Casa');
    expect(restored.syncKey, isNot(a.syncKey));
    expect(restored.idAlarma, id);
    expect(restored.categorias, ['Uno']);
    expect(restored.recurrence, 'weekly');
    expect((await notes.select(b.id!)).title, 'Nueva');
    expect(await notes.binItems('a'), isEmpty);
    await expectLater(notes.restoreLocal(key, 'a'), throwsStateError);
  });
  test(
    'lote atómico y deshacer sin sobrescribir ediciones posteriores',
    () async {
      final a = await add('A'), b = await add('B');
      final changes = await notes.editBatch([a, b], completed: true);
      expect((await notes.select(a.id!)).isCompleted, isTrue);
      await notes.undoNotes(changes);
      expect((await notes.select(a.id!)).isCompleted, isFalse);
      final stars = await notes.editBatch([a, b], important: true);
      final newer = await notes.select(b.id!);
      newer.title = 'Editada';
      await notes.update(newer);
      await expectLater(notes.undoNotes(stars), throwsStateError);
      expect((await notes.select(a.id!)).isImportant, isTrue);
      await expectLater(
        notes.editBatch([a, b], completed: true),
        throwsStateError,
      );
      expect((await notes.select(a.id!)).isCompleted, isFalse);
    },
  );
  test('deshacer edición y conservar la clave', () async {
    final a = await add('A'), b = await notes.select(a.id!);
    b.title = 'Cambiada';
    final changes = await notes.editBatch([a], replacement: b);
    expect((await notes.select(a.id!)).title, b.title);
    await notes.undoNotes(changes);
    expect((await notes.select(a.id!)).title, 'A');
    expect((await notes.select(a.id!)).syncKey, a.syncKey);
  });
}
