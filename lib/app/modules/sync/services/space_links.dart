part of 'spaces.dart';

RowData linkFields(CuadranteDay day) => {
  'shift_date': civil(day.dateTime!),
  'title': day.title ?? 'Turno',
  'description': day.description ?? '',
  'start_hour': day.startHour ?? '',
  'end_hour': day.endHour ?? '',
  'color': day.color ?? 'ff607d8b',
};
String fingerprint(RowData fields) =>
    sha256.convert(utf8.encode(jsonEncode(fields))).toString();

RowData saveParams(RowData row, bool note) => {
  'p_calendar_id': row['calendar_id'],
  'p_sync_key': row['sync_key'],
  'p_expected_revision': row['revision'],
  for (final k
      in note
          ? [
              'note_date',
              'title',
              'content',
              'site',
              'start_time_ms',
              'end_time_ms',
              'is_important',
              'notification_mode',
            ]
          : [
              'shift_date',
              'title',
              'description',
              'start_hour',
              'end_hour',
              'color',
            ])
    'p_$k': row[k],
};
String saveOperation(bool note) =>
    'save_shared_calendar_${note ? "note" : "shift"}';

class LinkPlan {
  final List<RowData> writes = [];
  final List<String> differences = [];
  final RowData revisions = {};
  final RowData hashes = {};
}

LinkPlan planLink(
  String uid,
  String cid,
  List<CuadranteDay> shifts,
  List<RowData> remote,
  RowData prior,
) {
  final result = LinkPlan();
  final known = prior['revisions'] as Map? ?? {};
  final hashes = prior['hashes'] as Map? ?? {};
  final byKey = {for (final row in remote) row['sync_key']: row};
  for (final day in shifts) {
    if (day.dateTime == null || day.syncKey == null) continue;
    final key = 'copy/$uid/${day.syncKey}';
    final fields = linkFields(day), hash = fingerprint(linkFields(day));
    final current = byKey[key];
    final rev = current?['revision'] ?? 0;
    final previous = known[key];
    final same =
        current != null &&
        current['is_deleted'] != true &&
        fields.keys.every((k) => (current[k] ?? '') == fields[k]);
    if (same) {
      result.revisions[key] = rev;
      result.hashes[key] = hash;
      continue;
    }
    final label = '${fields["shift_date"]} · ${fields["title"]}';
    if ((current != null && previous != rev) ||
        current?['is_deleted'] == true ||
        (current == null && previous != null)) {
      result.differences.add('Revisar · $label · se conserva el compartido');
      continue;
    }
    if (previous != null && hashes[key] == hash) continue;
    result.writes.add(
      saveParams({
        ...fields,
        'calendar_id': cid,
        'sync_key': key,
        'revision': rev,
      }, false),
    );
    result.differences.add(
      '${current == null ? "Añadir" : "Actualizar"} · $label',
    );
    result.hashes[key] = hash;
  }
  final local = {for (final d in shifts) 'copy/$uid/${d.syncKey}'};
  for (final k in known.keys) {
    if (!local.contains(k) && byKey[k]?['is_deleted'] == false) {
      result.differences.add(
        'Solo compartido · ${byKey[k]?["shift_date"]} · sin borrar',
      );
    }
  }
  return result;
}

Future<LinkPlan> loadLinkPlan(SpaceStore store, RowData link) async {
  final cid = link['calendar'] as String;
  final local = (await CalendarioDB.db.getCuadranteList())
      .where((t) => t.cuadranteName == link['name'])
      .toList();
  final remote = <RowData>[];
  while (store.active) {
    var query = Spaces.client
        .from('shared_calendar_shifts')
        .select()
        .eq('calendar_id', cid)
        .like('sync_key', 'copy/${store.uid}/%');
    if (remote.isNotEmpty) {
      query = query.gt('sync_key', remote.last['sync_key']);
    }
    final page = await query.order('sync_key').limit(250);
    if (page.isEmpty) break;
    remote.addAll(page);
  }
  if (!store.active) throw StateError('Sesión cambiada');
  return planLink(store.uid, cid, local, remote, link);
}

Future<void> commitLink(
  SpaceStore store,
  String key,
  RowData link,
  LinkPlan plan,
) async {
  final initial = store.prefs.getString(key);
  bool current() => store.active && store.prefs.getString(key) == initial;
  final revisions = {...?link['revisions'] as Map?, ...plan.revisions};
  final hashes = {...?link['hashes'] as Map?, ...plan.hashes};
  for (final params in plan.writes) {
    if (!current()) throw StateError('Vínculo o sesión cambiados');
    final revision = await Spaces.client.rpc(
      saveOperation(false),
      params: params,
    );
    if (revision is! num || revision <= 0) {
      throw StateError('Revisión no confirmada');
    }
    revisions[params['p_sync_key']] = revision;
  }
  if (current()) {
    await store.put(key, {
      ...link,
      'paused': false,
      'revisions': revisions,
      'hashes': hashes,
      'review': plan.differences
          .where((e) => e.startsWith('Revisar') || e.startsWith('Solo'))
          .length,
    });
  }
}

Future<void> syncLinks(Spaces spaces, SpaceStore store) async {
  for (final key in store.links) {
    final link = store.read(key);
    if (link == null ||
        link["paused"] == true ||
        !spaces.writable.any(
          (c) =>
              c['id'] == link['calendar'] && !spaces.hidden.contains(c['id']),
        )) {
      continue;
    }
    final shifts = (await CalendarioDB.db.getCuadranteList()).where(
      (t) => t.cuadranteName == link['name'],
    );
    final hashes = link['hashes'] as Map? ?? {};
    if (!shifts.any(
      (t) =>
          t.dateTime != null &&
          t.syncKey != null &&
          hashes['copy/${store.uid}/${t.syncKey}'] !=
              fingerprint(linkFields(t)),
    )) {
      continue;
    }
    final plan = await loadLinkPlan(store, link);
    if (store.active && jsonEncode(store.read(key)) == jsonEncode(link)) {
      await commitLink(store, key, link, plan);
    }
  }
}
