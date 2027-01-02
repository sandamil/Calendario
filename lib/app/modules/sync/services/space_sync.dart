part of 'spaces.dart';

Future<dynamic> spaceTool(String id, String op, [RowData args = const {}]) =>
    Spaces.client.rpc(
      'space_tools',
      params: {'cid': id, 'op': op, 'args': args},
    );

bool networkFailure(Object error) {
  if (error is TimeoutException || error is http.ClientException) return true;
  return error is PostgrestException &&
      ['502', '503', '504'].contains(error.code);
}

bool restoringSpaces = false;
Future<void> pauseSpaceLinks() async {
  final prefs = await SharedPreferences.getInstance();
  for (final key in prefs.getKeys().where(
    (k) => k.startsWith('spaces.v2.') && k.contains('.link.'),
  )) {
    final link = jsonDecode(prefs.getString(key)!) as RowData;
    link['paused'] = true;
    if (!await prefs.setString(key, jsonEncode(link))) {
      throw StateError('No se pudo pausar un vínculo.');
    }
  }
  _memory.clear();
}

class SpaceStore {
  SpaceStore(this.uid, this.prefs);
  final String uid;
  final SharedPreferences prefs;
  String get prefix => 'spaces.v2.$uid.';
  bool get active =>
      !restoringSpaces &&
      supabaseInitialized &&
      Spaces.client.auth.currentUser?.id == uid;
  bool get sending => _sending.contains(uid);
  bool get enabled => prefs.getBool('${prefix}offline') ?? false;
  String get pendingKey => '${prefix}pending.';
  String get linkPrefix => '${prefix}link.';
  List<String> get pending =>
      prefs.getKeys().where((k) => k.startsWith(pendingKey)).toList()..sort();
  List<String> get links =>
      prefs.getKeys().where((k) => k.startsWith(linkPrefix)).toList();
  RowData? read(String key) {
    final raw = prefs.getString(key);
    if (raw == null) return null;
    return jsonDecode(raw) as RowData;
  }

  Future<void> put(String key, RowData value) async {
    if (!await prefs.setString(key, jsonEncode(value))) {
      throw StateError('No queda espacio para guardar el cambio.');
    }
  }

  Future<void> clearCache() async {
    for (final key
        in prefs
            .getKeys()
            .where((k) => k.startsWith('${prefix}data.'))
            .toList()) {
      await prefs.remove(key);
    }
    _memory.remove(uid);
  }

  RowData? offlineList() {
    if (!enabled) return null;
    final entry = read('${prefix}data.list');
    if (entry == null ||
        DateTime.now().millisecondsSinceEpoch - entry['saved'] >
            const Duration(hours: 24).inMilliseconds) {
      return null;
    }
    return entry;
  }

  Future<void> remember(List<RowData> calendars) async {
    if (!enabled) return;
    final visible = [
      for (final c in calendars)
        if (c['legacy'] != true)
          {
            for (final k in ['id', 'name', 'color', 'level', 'mask', 'legacy'])
              k: c[k],
          },
    ];
    final ids = visible.map((c) => c['id']).toSet();
    for (final k in prefs.getKeys().where(
      (k) => k.startsWith('${prefix}data.month.'),
    )) {
      final snapshot = read(k);
      if (snapshot != null &&
          rows(snapshot['rows']).any((r) => !ids.contains(r['calendar_id']))) {
        await prefs.remove(k);
      }
    }
    await put('${prefix}data.list', {
      'saved': DateTime.now().millisecondsSinceEpoch,
      'calendars': visible,
      'audiences': [],
    });
  }

  RowData decorate(RowData c) {
    final settings = read('${prefix}style.${c['id']}');
    return {
      ...c,
      '_uid': uid,
      '_originalName': c['name'],
      '_originalColor': c['color'],
      ...?settings,
    };
  }

  Future<void> enqueue(String op, RowData params) async {
    if (!enabled) {
      throw StateError('Activa el modo sin conexión antes de editar.');
    }
    final key =
        '$pendingKey${DateTime.now().microsecondsSinceEpoch}.${eventKey()}';
    await put(key, {
      'op': op,
      'params': params,
      'saved': DateTime.now().toIso8601String(),
    });
  }

  Future<void> flush(Spaces s) async {
    if (!active || s.offline || !_sending.add(uid)) return;
    try {
      for (final key in pending) {
        if (!active) return;
        final item = read(key);
        if (item == null || item['issue'] != null) continue;
        final p = item['params'] as RowData;
        if (!s.calendars.any(
          (c) =>
              c['id'] == p['p_calendar_id'] &&
              spaceAllows(
                c,
                item['op'].toString().startsWith('tombstone_')
                    ? 4
                    : (p['p_expected_revision'] ?? 0) == 0
                    ? 1
                    : 2,
              ),
        )) {
          await put(key, {...item, 'issue': 'Permiso retirado'});
          continue;
        }
        try {
          await sendShared(item['op'], p);
          await prefs.remove(key);
        } catch (e) {
          if (networkFailure(e)) break;
          await put(key, {
            ...item,
            'issue': e is PostgrestException && e.code == '40001'
                ? 'Conflicto de versión'
                : 'Revisar permisos y datos',
          });
        }
      }
      if (active) await syncLinks(s, this);
    } finally {
      _sending.remove(uid);
    }
  }
}

final _sending = <String>{};
final _memory = <String, Map<String, RowData>>{};

Future<void> sendShared(String operation, RowData params) async {
  final revision = await Spaces.client
      .rpc(operation, params: params)
      .timeout(const Duration(seconds: 20));
  if (revision is! num || revision <= 0) {
    throw StateError('Sin confirmación del servidor');
  }
}

class QueuedChange implements Exception {}

Future<void> writeShared(
  String op,
  RowData params, {
  required String uid,
}) async {
  final store = SpaceStore(uid, await SharedPreferences.getInstance());
  if (!store.active) throw StateError('Sesión cambiada');
  try {
    await sendShared(op, params);
  } catch (e) {
    if (!networkFailure(e) || !store.enabled || !store.active) rethrow;
    await store.enqueue(op, params);
    throw QueuedChange();
  }
}

String eventIdentity(RowData r) =>
    jsonEncode([r['calendar_id'], r.containsKey('note_date'), r['sync_key']]);
List<RowData> mergeChanges(
  List<RowData> previous,
  Iterable<RowData> changes,
  String lo,
  String hi,
) {
  final map = {for (final r in previous) eventIdentity(r): r};
  for (final r in changes) {
    final key = eventIdentity(r);
    if ((map[key]?['revision'] ?? 0) > (r['revision'] ?? 0)) continue;
    final day = r['note_date'] ?? r['shift_date'];
    if (r['is_deleted'] == true ||
        day is! String ||
        day.compareTo(lo) < 0 ||
        day.compareTo(hi) >= 0) {
      map.remove(key);
    } else {
      map[key] = r;
    }
  }
  return map.values.toList();
}

extension SpaceWindow on Spaces {
  Future<List<CloudEvent>> syncedMonth(DateTime date) async {
    final store = SpaceStore(uid, await SharedPreferences.getInstance());
    final calendarsById = {
      for (final c in calendars)
        if (!hidden.contains(c['id']) && c['legacy'] != true)
          c['id'] as String: c,
    };
    final ids = calendarsById.keys.toList()..sort();
    if (ids.isEmpty) return [];
    final key = '${store.prefix}data.month.${civil(date)}.${ids.join(",")}';
    final memory = _memory.putIfAbsent(uid, () => {});
    final previous = memory[key] ?? (store.enabled ? store.read(key) : null);
    List<CloudEvent> events(RowData entry) => [
      for (final row in rows(entry['rows']))
        if (calendarsById.containsKey(row['calendar_id']))
          CloudEvent(
            calendarsById[row['calendar_id']]!,
            row,
            row.containsKey('note_date'),
          ),
    ]..sort((a, b) => a.time.compareTo(b.time));
    if (offline) {
      if (previous == null) throw StateError('Mes sin copia local');
      return events(previous);
    }
    final boundary = DateTime.parse(
      (await Spaces.client.rpc('get_sync_server_time')).toString(),
    ).toUtc();
    final since = DateTime.tryParse(previous?['cursor'] ?? '');
    List<RowData> data;
    if (previous == null ||
        since == null ||
        boundary.difference(since) > const Duration(days: 1)) {
      data = [for (final event in await month(date)) event.row];
    } else {
      final delta = <RowData>[];
      for (final batch in calendarBatches(ids)) {
        for (final kind in ['notes', 'shifts']) {
          var remaining = batch;
          String? last;
          while (remaining.isNotEmpty) {
            final slice = last == null ? remaining : [remaining.first];
            var query = Spaces.client
                .from('shared_calendar_$kind')
                .select()
                .inFilter('calendar_id', slice)
                .gte('updated_at', since.toIso8601String())
                .lte('updated_at', boundary.toIso8601String());
            if (last != null) query = query.gt('sync_key', last);
            final response = await query
                .order('calendar_id')
                .order('sync_key')
                .limit(250)
                .count(CountOption.exact);
            delta.addAll(response.data);
            if (response.data.length >= response.count) {
              remaining = remaining.sublist(slice.length);
              last = null;
            } else {
              if (response.data.isEmpty) throw StateError('Página incompleta');
              final tail = response.data.last;
              remaining = remaining.sublist(
                remaining.indexOf(tail['calendar_id'] as String),
              );
              last = tail['sync_key'] as String;
            }
          }
        }
      }
      data = mergeChanges(
        rows(previous['rows']),
        delta,
        civil(DateTime(date.year, date.month - 1)),
        civil(DateTime(date.year, date.month + 2)),
      );
    }
    if (!store.active) return [];
    final entry = {
      'rows': data,
      'cursor': boundary.subtract(const Duration(seconds: 5)).toIso8601String(),
    };
    if ((memory[key]?['cursor'] ?? '').toString().compareTo(
          entry['cursor'] as String,
        ) <=
        0) {
      memory[key] = entry;
    }
    while (memory.length > 4) {
      memory.remove(memory.keys.first);
    }
    if (store.enabled) {
      try {
        final stale = store.prefs
            .getKeys()
            .where(
              (k) => k.startsWith('${store.prefix}data.month.') && k != key,
            )
            .toList();
        while (stale.length >= 4) {
          await store.prefs.remove(stale.removeAt(0));
        }
        await store.put(key, memory[key] ?? entry);
      } catch (_) {
        cacheError = true;
      }
    }
    return events(memory[key] ?? entry);
  }
}

final liveSpacesProvider = Provider.autoDispose.family<void, String>((
  ref,
  uid,
) {
  if (!supabaseInitialized) return;
  RealtimeChannel? channel;
  Timer? timer;
  void update() {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 650), () {
      if (ref.mounted && Spaces.client.auth.currentUser?.id == uid) {
        ref.invalidate(spacesProvider);
      }
    });
  }

  void stop() {
    timer?.cancel();
    final old = channel;
    channel = null;
    if (old != null) unawaited(Spaces.client.removeChannel(old));
  }

  void start() {
    if (channel != null || Spaces.client.auth.currentUser?.id != uid) return;
    final next = Spaces.client.channel('agenda-${eventKey()}');
    channel = next;
    for (final name in ['shared_calendar_shifts', 'shared_calendar_notes']) {
      next.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: name,
        callback: (p) {
          if (!ref.mounted || channel != next) return;
          final row = p.newRecord;
          final spaces = ref.read(activeSpacesProvider);
          if (spaces == null ||
              spaces.uid != uid ||
              spaces.hidden.contains(row['calendar_id'])) {
            return;
          }
          final c = spaces.calendars
              .where(
                (v) => v['id'] == row['calendar_id'] && v['legacy'] != true,
              )
              .firstOrNull;
          if (c == null) return;
          if (row['updated_by'] != uid &&
              Spaces.visibilityStore?.getBool(
                    'spaces.v2.$uid.alert.${c['id']}',
                  ) ==
                  true) {
            spaceAlerts.value =
                'Cambios en ${c['name']} · ${row['note_date'] ?? row['shift_date']}';
          }
          update();
        },
      );
    }
    next.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed && channel == next) {
        update();
      }
    });
  }

  final listener = AppLifecycleListener(
    onPause: stop,
    onHide: stop,
    onResume: start,
  );
  final sub = SyncEvents.instance.localChanges.listen((_) {
    if (Spaces.visibilityStore?.getKeys().any(
          (key) => key.startsWith('spaces.v2.$uid.link.'),
        ) ==
        true) {
      update();
    }
  });
  ref.onDispose(() {
    listener.dispose();
    stop();
    unawaited(sub.cancel());
  });
  start();
});
final spaceAlerts = ValueNotifier<String?>(null);
