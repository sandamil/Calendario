import '../../data/local/task_database.dart';
import '../../data/local/persistence_coordinator.dart';
import '../sync/services/spaces.dart';
import '../sync/services/sync_identity.dart';
import '../sync/services/sync_events.dart';
import 'calendar_file.dart';
import 'ledger.dart';

/// Solo inserta. Una revisión inicial cero jamás sustituye una fila existente.
class SharedImport {
  final String user, calendar;
  SharedImport(this.user, this.calendar);
  void check() {
    if (Spaces.client.auth.currentUser?.id != user) {
      throw const FormatException('Cambió la sesión.');
    }
  }

  Future<void> setup() async {
    final db = await NotasDB.instance.db;
    await db.execute(
      'CREATE TABLE IF NOT EXISTS gcal_shared(batch TEXT, stamp INTEGER, account TEXT, calendar TEXT, localKey TEXT, revision INTEGER, PRIMARY KEY(batch,localKey))',
    );
  }

  Future<List<Candidate>> preview(List<Appointment> events) async {
    check();
    final known = <String>{}, similar = <String>{};
    String? last;
    while (true) {
      var query = Spaces.client
          .from('shared_calendar_notes')
          .select('sync_key,title,start_time_ms,is_deleted')
          .eq('calendar_id', calendar);
      if (last != null) query = query.gt('sync_key', last);
      final page = await query.order('sync_key').limit(500);
      if (page.isEmpty) break;
      for (final row in page) {
        known.add(row['sync_key']);
        if (row['is_deleted'] != true) {
          similar.add(digest([row['title'], row['start_time_ms']]));
        }
      }
      last = page.last['sync_key'];
    }
    return [
      for (final e in events)
        Candidate(
          e,
          {},
          null,
          known.add('gcal_${e.key}') &&
                  similar.add(digest([e.title, e.start.millisecondsSinceEpoch]))
              ? Decision.fresh
              : Decision.same,
        ),
    ];
  }

  Future<int> apply(List<Candidate> items, void Function(int) progress) async {
    await setup();
    final db = await NotasDB.instance.db;
    final batch = newSyncKey(), stamp = DateTime.now().millisecondsSinceEpoch;
    var count = 0;
    for (final c in items.where(
      (c) => c.selected && c.state == Decision.fresh,
    )) {
      check();
      final e = c.event, key = 'gcal_${e.key}';
      final revision = await Spaces.client.rpc(
        'save_shared_calendar_note',
        params: {
          'p_calendar_id': calendar,
          'p_sync_key': key,
          'p_expected_revision': 0,
          'p_note_date': dayKey(e.start),
          'p_title': e.title,
          'p_content': e.body,
          'p_site': e.place,
          'p_start_time_ms': e.start.millisecondsSinceEpoch,
          'p_end_time_ms': e.end.millisecondsSinceEpoch,
          'p_is_important': false,
          'p_notification_mode': 'notificacion',
        },
      );
      await PersistenceCoordinator.run(
        () => db.insert('gcal_shared', {
          'batch': batch,
          'stamp': stamp,
          'account': user,
          'calendar': calendar,
          'localKey': key,
          'revision': revision,
        }),
      );
      progress(++count);
    }
    SyncEvents.instance.notify();
    return count;
  }

  Future<List<Row>> history() async {
    check();
    await setup();
    final db = await NotasDB.instance.db;
    return db.rawQuery(
      'SELECT batch,stamp,count(*) n FROM gcal_shared WHERE account=? AND calendar=? GROUP BY batch,stamp ORDER BY stamp DESC',
      [user, calendar],
    );
  }

  Future<int> undo(String batch) async {
    final db = await NotasDB.instance.db;
    final log = await db.query(
      'gcal_shared',
      where: 'batch=? AND account=? AND calendar=?',
      whereArgs: [batch, user, calendar],
    );
    for (final row in log) {
      check();
      await Spaces.client.rpc(
        'tombstone_shared_calendar_note',
        params: {
          'p_calendar_id': calendar,
          'p_sync_key': row['localKey'],
          'p_expected_revision': row['revision'],
        },
      );
      await PersistenceCoordinator.run(
        () => db.delete(
          'gcal_shared',
          where: 'batch=? AND localKey=?',
          whereArgs: [batch, row['localKey']],
        ),
      );
    }
    SyncEvents.instance.notify();
    return log.length;
  }
}
