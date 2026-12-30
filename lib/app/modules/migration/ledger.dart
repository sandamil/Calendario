import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../data/local/calendar_database.dart';
import '../../data/local/task_database.dart';
import '../../data/local/persistence_coordinator.dart';
import '../../data/model/task_model.dart';
import '../../data/model/turno_type.dart';
import '../../data/model/cuadrante_day.dart';
import '../sync/services/sync_events.dart';
import '../sync/services/sync_identity.dart';
import 'calendar_file.dart';
import '../home/utils/shift_time_utils.dart';

enum Decision { fresh, same, update, conflict, local }

class Candidate {
  final Appointment event;
  final Row values;
  final Row? previous;
  final Decision state;
  bool selected;
  Candidate(this.event, this.values, this.previous, this.state)
    : selected = state == Decision.fresh;
}

String fingerprint(Row r) => digest(
  Map.fromEntries(
    (r.keys.toList()..sort())
        .where((k) => k != 'syncRevision')
        .map((k) => MapEntry(k, r[k])),
  ),
);
String duplicateKey(Row r) => digest([
  r['title']?.toString().trim().toLowerCase(),
  r['startTimeMilliseconds'] ?? r['datetime'],
  r['startHour'],
]);

class Ledger {
  final Database db;
  final bool shift;
  String get table => shift ? 'Cuadrante' : 'Notas';
  Ledger(this.db, this.shift);
  static Future<Ledger> open(bool shift) async => Ledger(
    shift ? (await CalendarioDB.db.database)! : await NotasDB.instance.db,
    shift,
  );
  Future<void> setup(DatabaseExecutor tx) async {
    await tx.execute(
      'CREATE TABLE IF NOT EXISTS gcal_log(seq INTEGER PRIMARY KEY, batch TEXT NOT NULL, stamp INTEGER NOT NULL, origin TEXT NOT NULL, ref TEXT NOT NULL, localKey TEXT NOT NULL, previous TEXT, saved TEXT NOT NULL, inputHash TEXT NOT NULL, undone INTEGER DEFAULT 0)',
    );
    await tx.execute(
      'CREATE TABLE IF NOT EXISTS gcal_sent(origin TEXT PRIMARY KEY,localKey TEXT NOT NULL,expected TEXT NOT NULL,actual TEXT NOT NULL)',
    );
    await tx.execute(
      'CREATE INDEX IF NOT EXISTS gcal_key ON gcal_log(localKey,undone,seq)',
    );
    await tx.execute(
      'CREATE INDEX IF NOT EXISTS gcal_origin ON gcal_log(origin,undone,seq)',
    );
  }

  Future<List<Candidate>> preview(
    List<Appointment> events,
    String destination, {
    TurnoType? type,
    bool alarms = true,
  }) => PersistenceCoordinator.run(() async {
    await setup(db);
    final existing = await db.query(table);
    final occupied = <String, List<CuadranteDay>>{};
    if (shift) {
      for (final r in existing) {
        (occupied[r['datetime'] as String] ??= []).add(CuadranteDay.fromMap(r));
      }
    }
    final keys = {for (final row in existing) row['syncKey']: row};
    final similar = existing.map(duplicateKey).toSet();
    final log = await db.query('gcal_log', where: 'undone=0', orderBy: 'seq');
    final sent = {
      for (final entry in await db.query('gcal_sent')) entry['origin']: entry,
    };
    final sources = {for (final row in log) row['origin']: row};
    final result = <Candidate>[];
    final seen = <String>{};
    for (final e in events) {
      final alarm = alarms && e.minutes != null
          ? e.start
                .subtract(Duration(minutes: e.minutes!))
                .millisecondsSinceEpoch
          : null;
      final row = shift
          ? CuadranteDay(
              cuadranteName: destination,
              title: type!.title,
              startHour: type.startHour,
              endHour: type.endHour,
              color: type.color,
              dateTime: e.start,
              description: [
                e.title,
                e.body,
                e.place,
              ].where((s) => s.isNotEmpty).join('\n'),
            ).toMap()
          : Task(
              title: e.title,
              site: e.place,
              notes: e.body,
              startTimeMilliseconds: e.start.millisecondsSinceEpoch,
              endTimeMilliseconds: e.end.millisecondsSinceEpoch,
              categorias: [destination],
              alarmaTimestamp: alarm,
              isAlarmaCreated: alarm != null,
            ).toMap();
      row.remove('id');
      row.remove('syncKey');
      row.remove('syncRevision');
      final last = sources[e.key];
      final previous = last == null ? null : keys[last['localKey']];
      Decision state;
      if (!seen.add(e.key)) {
        state = Decision.same;
      } else if (last == null) {
        state = similar.add(duplicateKey(row)) ? Decision.fresh : Decision.same;
      } else if (previous == null) {
        state = Decision.conflict;
      } else {
        final receipt = sent[e.key];
        final acknowledged =
            receipt != null && receipt['localKey'] == previous['syncKey'];
        final changed =
            (acknowledged ? receipt['expected'] : last['inputHash']) !=
            digest(row);
        final edited =
            fingerprint(previous) !=
            (acknowledged
                ? receipt['actual']
                : fingerprint(jsonDecode(last['saved'] as String)));
        state = edited
            ? (changed ? Decision.conflict : Decision.local)
            : (changed ? Decision.update : Decision.same);
      }
      if (shift && (state == Decision.fresh || state == Decision.update)) {
        final d = e.start;
        final item = CuadranteDay.fromMap({...row, 'id': -1});
        final nearby = [
          for (final delta in [-1, 0, 1])
            ...?occupied[dayKey(DateTime(d.year, d.month, d.day + delta))],
        ];
        if (ShiftTimeUtils.conflictsFor(
          item,
          nearby,
          ignoreId: previous?['id'] as int?,
        ).isNotEmpty) {
          state = Decision.conflict;
        } else {
          (occupied[row['datetime'] as String] ??= []).add(item);
        }
      }
      result.add(Candidate(e, row, previous, state));
    }
    return result;
  });
  Future<int> apply(
    List<Candidate> list, {
    void Function(int)? progress,
  }) => PersistenceCoordinator.run(() async {
    final selected = list
        .where(
          (c) =>
              c.selected &&
              (c.state == Decision.fresh || c.state == Decision.update),
        )
        .toList();
    if (selected.isEmpty) return 0;
    final batch = newSyncKey(), stamp = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((tx) async {
      await setup(tx);
      final existing = await tx.query(table);
      final known = existing.map(duplicateKey).toSet();
      final origins = (await tx.query(
        'gcal_log',
        columns: ['origin'],
        where: 'undone=0',
      )).map((r) => r['origin']).toSet();
      final before = {for (final row in existing) row['syncKey']: row};
      for (var i = 0; i < selected.length; i += 100) {
        final changes = <String, Candidate>{};
        final write = tx.batch();
        for (final item in selected.skip(i).take(100)) {
          final old = item.previous;
          final key = old?['syncKey'] as String? ?? newSyncKey();
          final patch = <String, dynamic>{...item.values, 'syncKey': key};
          if (old == null) {
            if (!origins.add(item.event.key) ||
                !known.add(duplicateKey(patch))) {
              throw const FormatException(
                'La agenda cambió. Repite el análisis.',
              );
            }
            write.insert(table, patch);
          } else {
            final actual = before[key];
            if (actual == null || fingerprint(actual) != fingerprint(old)) {
              throw const FormatException(
                'Se ha editado una cita. Vuelve a analizar.',
              );
            }
            if (duplicateKey(old) != duplicateKey(patch) &&
                !known.add(duplicateKey(patch))) {
              throw const FormatException(
                'Ya existe una cita en ese horario con el mismo título.',
              );
            }
            write.delete(
              'gcal_sent',
              where: 'origin=?',
              whereArgs: [item.event.key],
            );
            write.update(table, patch, where: 'syncKey=?', whereArgs: [key]);
          }
          changes[key] = item;
        }
        await write.commit(noResult: true);
        final actual = await tx.query(
          table,
          where: 'syncKey IN (${List.filled(changes.length, "?").join(",")})',
          whereArgs: changes.keys.toList(),
        );
        if (actual.length != changes.length) {
          throw const FormatException('No se pudo verificar el lote.');
        }
        final journal = tx.batch();
        for (final saved in actual) {
          final key = saved['syncKey'] as String;
          final item = changes[key]!;
          final e = item.event;
          journal.insert('gcal_log', {
            'batch': batch,
            'stamp': stamp,
            'origin': e.key,
            'ref': jsonEncode([e.source, e.googleId, e.etag]),
            'localKey': key,
            'previous': item.previous == null
                ? null
                : jsonEncode(item.previous),
            'saved': jsonEncode(saved),
            'inputHash': digest(item.values),
          });
        }
        await journal.commit(noResult: true);
        progress?.call(i + actual.length);
      }
    });
    SyncEvents.instance.notifyLocalChange();
    SyncEvents.instance.notify();
    return selected.length;
  });
  Future<void> checkCurrent(Candidate item) async {
    final old = item.previous!;
    final actual = (await db.query(
      table,
      where: 'syncKey=?',
      whereArgs: [old['syncKey']],
    )).singleOrNull;
    if (actual == null || fingerprint(old) != fingerprint(actual)) {
      throw const FormatException('La cita local cambió. Vuelve a comparar.');
    }
  }

  Future<void> published(Candidate item) =>
      PersistenceCoordinator.run(() async {
        await checkCurrent(item);
        final old = item.previous!;
        final next = {...item.values};
        for (final key in [
          'title',
          'site',
          'startTimeMilliseconds',
          'endTimeMilliseconds',
        ]) {
          next[key] = old[key];
        }
        await db.insert('gcal_sent', {
          'origin': item.event.key,
          'localKey': old['syncKey'],
          'expected': digest(next),
          'actual': fingerprint(old),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      });
  Future<List<Row>> history() async {
    await setup(db);
    return db.rawQuery(
      'SELECT batch,stamp,count(*) AS n FROM gcal_log WHERE undone=0 GROUP BY batch,stamp ORDER BY stamp DESC',
    );
  }

  Future<int> undo(String batch) => PersistenceCoordinator.run(() async {
    final count = await db.transaction((tx) async {
      final log = await tx.query(
        'gcal_log',
        where: 'batch=? AND undone=0',
        whereArgs: [batch],
        orderBy: 'seq DESC',
      );
      for (final entry in log) {
        final key = entry['localKey'];
        final now = (await tx.query(
          table,
          where: 'syncKey=?',
          whereArgs: [key],
        )).singleOrNull;
        final later = await tx.query(
          'gcal_log',
          where: 'localKey=? AND seq>? AND undone=0',
          whereArgs: [key, entry['seq']],
          limit: 1,
        );
        if (later.isNotEmpty ||
            now == null ||
            fingerprint(now) !=
                fingerprint(jsonDecode(entry['saved'] as String))) {
          throw const FormatException(
            'Hay cambios posteriores. Se conserva el lote completo.',
          );
        }
        if (entry['previous'] == null) {
          await tx.delete(table, where: 'syncKey=?', whereArgs: [key]);
        } else {
          final old = jsonDecode(entry['previous'] as String) as Row;
          old.remove('id');
          old.remove('syncRevision');
          await tx.update(table, old, where: 'syncKey=?', whereArgs: [key]);
        }
      }
      await tx.delete('gcal_log', where: 'batch=?', whereArgs: [batch]);
      return log.length;
    });
    SyncEvents.instance.notifyLocalChange();
    SyncEvents.instance.notify();
    return count;
  });
}
