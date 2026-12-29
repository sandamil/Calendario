import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../model/task_model.dart';
import '../../modules/sync/services/sync_events.dart';
import '../../modules/sync/services/sync_identity.dart';
import 'persistence_coordinator.dart';
import 'task_database.dart';

typedef NoteRow = Map<String, Object?>;
typedef NoteChange = ({NoteRow before, NoteRow after});
typedef BinItem = ({int token, String title, int removed});

Future<void> _ensureBin(DatabaseExecutor db) => db.execute('''
 CREATE TABLE IF NOT EXISTS local_note_bin(
 token INTEGER PRIMARY KEY AUTOINCREMENT, owner TEXT NOT NULL,
 removed INTEGER NOT NULL, snapshot TEXT NOT NULL)
''');

extension LocalNoteActions on NotasDB {
  Future<T> _change<T>(Future<T> Function(Transaction) operation) =>
      PersistenceCoordinator.run(() async {
        final value = await (await db).transaction(operation);
        SyncEvents.instance.notifyLocalChange();
        return value;
      });

  Future<NoteRow> _row(Transaction tx, int id) async {
    final found = await tx.query(taskTable, where: 'id=?', whereArgs: [id]);
    if (found.isEmpty) throw StateError('La nota ya no existe');
    return found.single;
  }

  // El diario de deshacer solo vive mientras se muestra la acción.
  Future<List<NoteChange>> editBatch(
    List<Task> tasks, {
    bool? completed,
    bool? important,
    Task? replacement,
  }) => _change((tx) async {
    if (tasks.isEmpty || replacement != null && tasks.length != 1) {
      throw ArgumentError('Selección no válida');
    }
    final changes = <NoteChange>[];
    for (final task in tasks) {
      final id = task.id!;
      final before = await _row(tx, id);
      if (before['syncKey'] != task.syncKey ||
          (before['syncRevision'] ?? 0) != (task.syncRevision ?? 0) ||
          before['title'] != task.title ||
          (completed != null &&
              (before['isCompleted'] == 1) != task.isCompleted) ||
          (important != null &&
              (before['isImportant'] == 1) != (task.isImportant == true))) {
        throw StateError('La selección ha cambiado');
      }
      if (replacement != null) {
        final stored = Task.fromMap(before).toMap();
        if (task.toMap().entries.any((e) => stored[e.key] != e.value)) {
          throw StateError('La nota se modificó durante la edición');
        }
      }
      if (replacement != null &&
          (replacement.id != id || replacement.syncKey != task.syncKey)) {
        throw StateError('Identidad diferente');
      }
      final patch = <String, Object?>{
        ...?replacement?.toMap(),
        if (completed != null) 'isCompleted': completed ? 1 : 0,
        if (important != null) 'isImportant': important ? 1 : 0,
      };
      if (patch.entries.every((e) => before[e.key] == e.value)) continue;
      await tx.update(taskTable, patch, where: 'id=?', whereArgs: [id]);
      changes.add((before: before, after: await _row(tx, id)));
    }
    return changes;
  });

  Future<void> undoNotes(List<NoteChange> changes) => _change((tx) async {
    for (final change in changes) {
      final id = change.after['id'] as int;
      final current = await _row(tx, id);
      if (change.after.entries.any((e) => current[e.key] != e.value)) {
        throw StateError('Se ha editado después');
      }
      await tx.update(taskTable, change.before, where: 'id=?', whereArgs: [id]);
    }
  });

  Future<int> moveToBin(Task task, String owner) => _change((tx) async {
    await _ensureBin(tx);
    final row = await _row(tx, task.id!);
    final stored = Task.fromMap(row).toMap();
    final expected = task.seriesSnapshot ?? task.toMap();
    if (expected.entries.any((e) => stored[e.key] != e.value)) {
      throw StateError('La nota ha cambiado');
    }
    final snapshot = {...row};
    if ((await tx.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type='table' AND name='local_occurrences'",
    )).isNotEmpty) {
      snapshot['localDates'] = await tx.query(
        'local_occurrences',
        where: 'series=?',
        whereArgs: [task.syncKey],
      );
      await tx.delete(
        'local_occurrences',
        where: 'series=?',
        whereArgs: [task.syncKey],
      );
    }
    final token = await tx.insert('local_note_bin', {
      'owner': owner,
      'removed': DateTime.now().millisecondsSinceEpoch,
      'snapshot': jsonEncode(snapshot),
    });
    await tx.delete(taskTable, where: 'id=?', whereArgs: [task.id]);
    return token;
  });

  Future<List<BinItem>> binItems(String owner) =>
      PersistenceCoordinator.run(() async {
        final client = await db;
        await _ensureBin(client);
        final result = await client.query(
          'local_note_bin',
          where: 'owner=?',
          whereArgs: [owner],
          orderBy: 'token DESC',
        );
        return [
          for (final r in result)
            (
              token: r['token'] as int,
              removed: r['removed'] as int,
              title:
                  (jsonDecode(r['snapshot'] as String)['title'] as String?) ??
                  'Nota',
            ),
        ];
      });

  Future<void> editOccurrence(Task task, String title, String body) =>
      _change((tx) async {
        final original = task.seriesSnapshot;
        final instant = task.startTimeMilliseconds!;
        final key = task.syncKey;
        final stored = Task.fromMap(await _row(tx, task.id!)).toMap();
        if (original == null ||
            key == null ||
            task.recurrence.isEmpty ||
            original.entries.any((e) => stored[e.key] != e.value)) {
          throw StateError('Serie modificada');
        }
        await tx.execute(
          'CREATE TABLE IF NOT EXISTS local_occurrences(series TEXT NOT NULL, instant INTEGER NOT NULL,title TEXT NOT NULL,body TEXT NOT NULL,PRIMARY KEY(series,instant))',
        );
        final args = [key, instant];
        const where = 'series=? AND instant=?';
        final prior = (await tx.query(
          'local_occurrences',
          where: where,
          whereArgs: args,
        )).firstOrNull;
        final expected = task.overrides?[instant];
        if (prior?['title'] != expected?.title ||
            prior?['body'] != expected?.body) {
          throw StateError('Fecha modificada');
        }
        await tx.delete('local_occurrences', where: where, whereArgs: args);
        if (title != original['title'] || body != (original['notes'] ?? '')) {
          await tx.insert('local_occurrences', {
            'series': key,
            'instant': instant,
            'title': title,
            'body': body,
          });
        }
      });

  Future<String> exportBin(String owner) =>
      PersistenceCoordinator.run(() async {
        final client = await db;
        await _ensureBin(client);
        final rows = await client.query(
          'local_note_bin',
          where: 'owner=?',
          whereArgs: [owner],
        );
        return jsonEncode({
          'format': 'calendario-papelera-1',
          'items': [
            for (final r in rows)
              {
                'removed': r['removed'],
                'note': jsonDecode(r['snapshot'] as String),
              },
          ],
        });
      });

  Future<void> purgeBin(String owner, List<int> tokens) => _change((tx) async {
    for (final token in tokens) {
      await tx.delete(
        'local_note_bin',
        where: 'owner=? AND token=?',
        whereArgs: [owner, token],
      );
    }
  });

  Future<int> restoreLocal(int token, String owner) => _change((tx) async {
    final entry = (await tx.query(
      'local_note_bin',
      where: 'token=? AND owner=?',
      whereArgs: [token, owner],
    )).single;
    final row = jsonDecode(entry['snapshot'] as String) as Map<String, dynamic>;
    row.removeWhere((k, v) => k == 'id' || k.startsWith('systemCalendar'));
    row['syncKey'] = newSyncKey();
    for (final date in (row.remove('localDates') as List? ?? [])) {
      await tx.insert('local_occurrences', {
        ...Map<String, dynamic>.from(date as Map),
        'series': row['syncKey'],
      });
    }
    row['syncRevision'] = 0;
    row['idAlarma'] = null;
    final id = await tx.insert(taskTable, row);
    if (row['isAlarmaCreated'] == 1) {
      await tx.update(
        taskTable,
        {'idAlarma': id},
        where: 'id=?',
        whereArgs: [id],
      );
    }
    await tx.delete(
      'local_note_bin',
      where: 'token=? AND owner=?',
      whereArgs: [token, owner],
    );
    return id;
  });
}
