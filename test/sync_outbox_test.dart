import 'dart:io';

import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/calendario_sistema/services/system_calendar_service.dart';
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

  test('Resolver una versión concreta aplica la nube y confirma en la misma transacción', () async {
    final id = await calendar.addCuadranteItem(
      CuadranteDay(
        cuadranteName: 'Casa',
        title: 'M',
        dateTime: DateTime(2027, 1, 1),
      ),
    );
    final change = (await calendar.pendingSyncChanges()).single;
    final key = change['sync_key'];
    final row = {
      'sync_key': key,
      'revision': 8,
      'title': 'T',
      'shift_date': '2027-01-01',
      'color': 'ff112233',
    };
    expect(await calendar.applyRemoteShift(row, calendarName: 'Casa'), isFalse);
    expect(
      await calendar.applyRemoteShift(
        row,
        calendarName: 'Casa',
        resolving: change,
      ),
      isTrue,
    );
    expect((await calendar.getCuadranteList()).single.title, 'T');
    expect(await calendar.pendingSyncChanges(), isEmpty);
    await calendar.deleteItemID(id);
    final deletion = (await calendar.pendingSyncChanges()).single;
    expect(deletion['scope'], 'Casa');
    expect(deletion['base_revision'], 8);
    expect(
      await calendar.applyRemoteShift(
        row,
        calendarName: 'Casa',
        resolving: change,
      ),
      isFalse,
    );
    expect(await calendar.pendingSyncChanges(), hasLength(1));
  });
  test('Una edición posterior protege la nota hasta decidir sobre la versión nueva', () async {
    final id = await notes.insertNotas(Task(title: 'Local', notes: 'Original'));
    final old = (await notes.pendingSyncChanges()).single;
    final local = await notes.select(id);
    local.title = 'Nueva';
    await notes.update(local);
    final remote = {
      'sync_key': old['sync_key'],
      'title': 'Remota',
      'content': 'Contenido',
      'revision': 7,
      'note_date': '2027-01-01',
    };
    expect(await notes.applyRemoteNote(remote, resolving: old), isFalse);
    await notes.acknowledgeSyncChanges([old]);
    final next = (await notes.pendingSyncChanges()).single;
    expect(await notes.applyRemoteNote(remote, resolving: next), isTrue);
    expect((await notes.select(id)).title, 'Remota');
    expect(await notes.pendingSyncChanges(), isEmpty);
  });
  test('turnos registran altas y borrados en la cola local', () async {
    final id = await calendar.addCuadranteItem(
      CuadranteDay(
        cuadranteName: 'Trabajo',
        title: 'Mañana',
        dateTime: DateTime(2026, 11, 16),
        startHour: '07:00',
        endHour: '15:00',
      ),
    );

    var pending = await calendar.pendingSyncChanges();
    expect(pending, hasLength(1));
    expect(pending.single['operation'], 'upsert');
    final key = pending.single['sync_key'];
    expect(key, isNotEmpty);
    expect(await calendar.hasPendingSyncChange(key.toString()), isTrue);

    await calendar.acknowledgeSyncChanges(pending);
    expect(await calendar.pendingSyncChanges(), isEmpty);
    expect(await calendar.hasPendingSyncChange(key.toString()), isFalse);

    await calendar.deleteItemID(id);
    pending = await calendar.pendingSyncChanges();
    expect(pending, hasLength(1));
    expect(pending.single['sync_key'], key);
    expect(pending.single['operation'], 'delete');
  });

  test('notas registran altas, ediciones y borrados', () async {
    final id = await notes.insertNotas(
      Task(
        title: 'Comprar',
        notes: 'Leche',
        startTimeMilliseconds: DateTime(
          2026,
          11,
          16,
          10,
        ).millisecondsSinceEpoch,
      ),
    );

    var pending = await notes.pendingSyncChanges();
    expect(pending, hasLength(1));
    expect(pending.single['operation'], 'upsert');
    final key = pending.single['sync_key'];
    expect(key, isNotEmpty);
    expect(await notes.hasPendingSyncChange(key.toString()), isTrue);

    await notes.acknowledgeSyncChanges(pending);
    expect(await notes.hasPendingSyncChange(key.toString()), isFalse);
    final note = await notes.select(id);
    note.notes = 'Leche y pan';
    await notes.update(note);

    pending = await notes.pendingSyncChanges();
    expect(pending, hasLength(1));
    expect(pending.single['sync_key'], key);
    expect(pending.single['operation'], 'upsert');

    await notes.acknowledgeSyncChanges(pending);
    await notes.delete(id);
    pending = await notes.pendingSyncChanges();
    expect(pending, hasLength(1));
    expect(pending.single['sync_key'], key);
    expect(pending.single['operation'], 'delete');
  });

  test(
    'un cambio remoto no pisa turnos ni notas con cambios locales pendientes',
    () async {
      await calendar.addCuadranteItem(
        CuadranteDay(
          cuadranteName: 'Trabajo',
          title: 'Mi cambio local',
          dateTime: DateTime(2026, 11, 16),
          startHour: '07:00',
          endHour: '15:00',
        ),
      );
      final shiftKey = (await calendar.pendingSyncChanges()).single['sync_key']
          .toString();
      final shiftApplied = await calendar.applyRemoteShift({
        'sync_key': shiftKey,
        'revision': 1,
        'shift_date': '2026-11-16',
        'title': 'Cambio remoto',
        'description': '',
        'start_hour': '15:00',
        'end_hour': '22:00',
        'color': '#00AA00',
        'is_deleted': false,
      }, calendarName: 'Trabajo');
      expect(shiftApplied, isFalse);
      expect(
        (await calendar.getCuadranteList()).single.title,
        'Mi cambio local',
      );

      final noteId = await notes.insertNotas(
        Task(title: 'Nota local', notes: 'Contenido local'),
      );
      final note = await notes.select(noteId);
      final noteKey = note.syncKey!;
      final noteApplied = await notes.applyRemoteNote({
        'sync_key': noteKey,
        'revision': 1,
        'title': 'Nota remota',
        'content': 'Contenido remoto',
        'is_deleted': false,
      });
      expect(noteApplied, isFalse);
      expect((await notes.select(noteId)).title, 'Nota local');
      expect(await calendar.hasPendingSyncChange(shiftKey), isTrue);
      expect(await notes.hasPendingSyncChange(noteKey), isTrue);
    },
  );

  test(
    'aplicar cambios remotos no los vuelve a meter en la cola local',
    () async {
      await calendar.applyRemoteShift({
        'sync_key': 'remote-shift-1',
        'revision': 1,
        'calendar_name': 'Trabajo',
        'shift_date': '2026-11-16',
        'title': 'Tarde',
        'description': '',
        'start_hour': '15:00',
        'end_hour': '22:00',
        'color': '#00AA00',
        'is_deleted': false,
      }, calendarName: 'Trabajo');
      await notes.applyRemoteNote({
        'sync_key': 'remote-note-1',
        'revision': 1,
        'title': 'Cita',
        'content': 'Médico',
        'site': 'Centro',
        'start_time_ms': DateTime(2026, 11, 16, 12).millisecondsSinceEpoch,
        'end_time_ms': null,
        'is_important': true,
        'notification_mode': 'notificacion',
        'is_deleted': false,
      });

      expect(await calendar.pendingSyncChanges(), isEmpty);
      expect(await notes.pendingSyncChanges(), isEmpty);
      expect((await calendar.getCuadranteList()).single.title, 'Tarde');
      expect((await notes.getNotesFromDB()).single.title, 'Cita');
    },
  );

  test('la identidad de eventos del sistema persiste en SQLite', () async {
    final task = Task(
      title: 'Consulta',
      systemCalendarId: 7,
      systemCalendarEventId: 'event-42',
      systemCalendarOccurrenceStartMs: 1798000000000,
      systemCalendarTitle: 'Consulta',
      systemCalendarDescription: 'Revision',
      systemCalendarLocation: 'Centro',
      systemCalendarSourceStartMs: 1798000000000,
      systemCalendarSourceEndMs: 1798003600000,
    );
    final id = await notes.insertNotas(task);
    final loaded = await notes.select(id);
    expect(loaded.systemCalendarId, 7);
    expect(loaded.systemCalendarEventId, 'event-42');
    expect(loaded.systemCalendarOccurrenceStartMs, 1798000000000);
    expect(loaded.systemCalendarDescription, 'Revision');
    expect(
      (await notes.getNotesFromDB()).single.systemCalendarEventId,
      'event-42',
    );
  });

  test(
    'importar dos ocurrencias recurrentes del mismo evento no las fusiona',
    () async {
      final first = DateTime(2026, 12, 24, 9).millisecondsSinceEpoch;
      final second = DateTime(2026, 12, 31, 9).millisecondsSinceEpoch;
      final result = await SystemCalendarService.importEventsForTesting(
        database: notes,
        events: [
          SystemCalendarEvent(
            id: 'rec-1',
            calendarId: 5,
            title: 'Turno',
            startMs: first,
            endMs: first + 3600000,
          ),
          SystemCalendarEvent(
            id: 'rec-1',
            calendarId: 5,
            title: 'Turno',
            startMs: second,
            endMs: second + 3600000,
          ),
        ],
      );
      expect(result.imported, 2);
      final saved = await notes.getNotesFromDB();
      expect(saved, hasLength(2));
      expect(saved.map((n) => n.systemCalendarOccurrenceStartMs).toSet(), {
        first,
        second,
      });
      final repeated = await SystemCalendarService.importEventsForTesting(
        database: notes,
        events: [
          SystemCalendarEvent(
            id: 'rec-1',
            calendarId: 5,
            title: 'Turno',
            startMs: first,
            endMs: first + 3600000,
          ),
          SystemCalendarEvent(
            id: 'rec-1',
            calendarId: 5,
            title: 'Turno',
            startMs: second,
            endMs: second + 3600000,
          ),
        ],
      );
      expect(repeated.imported, 0);
      expect((await notes.getNotesFromDB()), hasLength(2));
    },
  );

  test(
    'reimportar evento unico actualiza origen sin pisar contenido local',
    () async {
      final start = DateTime(2026, 12, 24, 9).millisecondsSinceEpoch;
      await SystemCalendarService.importEventsForTesting(
        database: notes,
        events: [
          SystemCalendarEvent(
            id: 'single-1',
            calendarId: 8,
            title: 'Cita inicial',
            description: 'Texto original',
            location: 'Centro',
            startMs: start,
            endMs: start + 3600000,
          ),
        ],
      );
      final note = (await notes.getNotesFromDB()).single;
      note.notes = 'Mi anotacion personal';
      note.categorias = ['Personal'];
      await notes.update(note);

      final moved = start + 30 * 60000;
      final result = await SystemCalendarService.importEventsForTesting(
        database: notes,
        events: [
          SystemCalendarEvent(
            id: 'single-1',
            calendarId: 8,
            title: 'Cita modificada',
            description: 'Texto actualizado',
            location: 'Hospital',
            startMs: moved,
            endMs: moved + 7200000,
          ),
        ],
      );
      expect(result.updated, 1);
      final saved = (await notes.getNotesFromDB()).single;
      expect(saved.title, 'Cita modificada');
      expect(saved.startTimeMilliseconds, moved);
      expect(saved.endTimeMilliseconds, moved + 7200000);
      expect(saved.notes, 'Mi anotacion personal');
      expect(saved.categorias, ['Personal']);
    },
  );
}
