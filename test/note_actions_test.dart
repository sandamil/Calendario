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
