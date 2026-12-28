import 'package:calendario2/app/data/local/backup_service.dart';

import 'dart:io';

import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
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

  test('la restauración conserva las operaciones locales previas y sus identificadores', () async {
    final db = await calendar.database;
    final ndb = await notes.db;
    await notes.insertNotas(
      Task(
        title: 'Prueba',
        startTimeMilliseconds: DateTime(2027).millisecondsSinceEpoch,
      ),
    );
    await calendar.addCuadranteItem(
      CuadranteDay(
        cuadranteName: 'local',
        title: 'M',
        dateTime: DateTime(2027),
      ),
    );
    final a = await calendar.pendingSyncChanges(),
        b = await notes.pendingSyncChanges();
    expect(a, isNotEmpty);
    expect(b, isNotEmpty);
    final copy = await AppBackupService.createBackupJson(
      calendarDatabase: db,
      notesDatabase: ndb,
    );
    await AppBackupService.restoreBackupJson(
      copy,
      calendarDatabase: db,
      notesDatabase: ndb,
    );
    expect(await calendar.pendingSyncChanges(), a);
    expect(await notes.pendingSyncChanges(), b);
  });

  test('seleccionar una nota solo encola su clave', () async {
    for (final key in ['privada', 'compartida']) {
      await notes.insertNotas(
        Task(
          syncKey: key,
          title: key,
          startTimeMilliseconds: DateTime(2027).millisecondsSinceEpoch,
        ),
      );
    }
    await notes.acknowledgeSyncChanges(await notes.pendingSyncChanges());
    await notes.queueSelected({'compartida'});
    expect((await notes.pendingSyncChanges()).single['sync_key'], 'compartida');
  });

  test('restaurar copia anterior sobre altas ya confirmadas', () async {
    final db = await calendar.database;
    final ndb = await notes.db;
    final old = await AppBackupService.createBackupJson(
      calendarDatabase: db,
      notesDatabase: ndb,
    );
    await calendar.addCuadranteItem(
      CuadranteDay(
        cuadranteName: 'QA',
        title: 'M',
        dateTime: DateTime(2027, 1, 1),
        startHour: '08:00',
        endHour: '16:00',
      ),
    );
    await notes.insertNotas(
      Task(
        title: 'QA',
        startTimeMilliseconds: DateTime(2027, 1, 1).millisecondsSinceEpoch,
      ),
    );
    await calendar.acknowledgeSyncChanges(await calendar.pendingSyncChanges());
    await notes.acknowledgeSyncChanges(await notes.pendingSyncChanges());
    expect(await notes.pendingSyncChanges(), isEmpty);
    expect(await calendar.pendingSyncChanges(), isEmpty);
    await AppBackupService.restoreBackupJson(
      old,
      calendarDatabase: db,
      notesDatabase: ndb,
    );
    expect(await notes.pendingSyncChanges(), isEmpty);
    expect(await calendar.pendingSyncChanges(), isEmpty);
  });
}
