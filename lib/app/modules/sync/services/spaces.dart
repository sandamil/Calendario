import 'package:crypto/crypto.dart';

import 'dart:async';

import 'package:http/http.dart' as http;

import 'sync_events.dart';
import '../../../data/model/cuadrante_day.dart';

import 'dart:convert';

import '../../notas/services/android_calendar.dart';
import '../../../data/local/calendar_database.dart';
import '../../../data/model/shared_shift_type.dart';
import '../../../data/model/turno_type.dart';

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/auth_provider.dart';
import '../../../../config/supabase_config.dart';
import '../../home/providers/calendar_providers.dart';

part 'space_sync.dart';
part 'space_links.dart';

typedef RowData = Map<String, dynamic>;
List<RowData> rows(dynamic list) => (list as List? ?? []).cast<RowData>();
bool spaceAllows(RowData c, int bit) =>
    c['level'] >= 2 && ((c['mask'] as int? ?? 7) & bit) != 0;
const levels = ['Sin acceso', 'Puede ver', 'Puede editar', 'Propietario'];
String civil(DateTime d) => d.toIso8601String().substring(0, 10);
String eventKey() => List.generate(
  16,
  (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
Color tint(RowData c) =>
    Color(int.parse('ff${c['color'].substring(1)}', radix: 16));
int effective(RowData c, RowData a, List<RowData> audiences) {
  final rights = c['rights'] as Map? ?? {};
  int level = rights[a['id']] ?? 0;
  if (a['account'] != null &&
      (c['members'] as List? ?? []).contains(a['account'])) {
    level = 2;
  }
  for (final g in audiences) {
    if ((g['people'] as List? ?? []).contains(a['id'])) {
      level = max(level, (rights[g['id']] ?? 0) as int);
    }
  }
  return level;
}

String accessSources(RowData c, RowData a, List<RowData> audiences) {
  final rights = c['rights'] as Map? ?? {};
  final sources = <String>[
    if (rights[a['id']] != null) 'Directo · ${levels[rights[a['id']]]}',
    if (a['account'] != null &&
        (c['members'] as List? ?? []).contains(a['account']))
      'Miembro anterior · Puede editar',
    for (final g in audiences)
      if ((g['people'] as List? ?? []).contains(a['id']) &&
          rights[g['id']] != null)
        '${g['name']} · ${levels[rights[g['id']]]}',
  ];
  return sources.join('\n');
}

Iterable<List<String>> calendarBatches(Iterable<String> ids) sync* {
  final sorted = ids.toSet().toList()..sort();
  for (var i = 0; i < sorted.length; i += 10) {
    yield sorted.sublist(i, min(i + 10, sorted.length));
  }
}

class Spaces {
  final String uid;
  bool offline = false, cacheError = false;
  final List<RowData> calendars, audiences;
  final Set<String> hidden;
  Set<String> linkedNotes = {};
  bool showNote(String? key, int? revision) =>
      hiddenLegacy == null ||
      ((revision ?? 0) == 0 && !linkedNotes.contains(key));
  Spaces(this.uid, RowData data, this.hidden)
    : calendars = rows(data['calendars']),
      audiences = rows(data['audiences']);
  static SupabaseClient get client => Supabase.instance.client;
  static Future<RowData> call(String op, [RowData args = const {}]) async =>
      await client.rpc('calendar_spaces', params: {'op': op, 'args': args})
          as RowData;
  // Only a local visibility mask. It must never authorize reads or writes.
  static SharedPreferences? visibilityStore;
  static Spaces? offlineMask(SharedPreferences prefs, String uid) {
    final ids = prefs.getStringList('hidden_spaces_$uid') ?? const <String>[];
    final saved = prefs.getStringList('legacy_mask_$uid');
    final same = prefs.getString('calendar_cached_uid') == uid;
    final id =
        saved?.firstOrNull ??
        (same ? prefs.getString('supabase_shared_calendar_id') : null);
    final name =
        saved?.lastOrNull ??
        (same ? prefs.getString('supabase_shared_calendar_name') : null);
    if (id == null || name == null || !ids.contains(id)) return null;
    return Spaces(
        uid,
        {
          'calendars': [
            {'id': id, 'name': name, 'legacy': true, 'level': 0},
          ],
        },
        {id},
      )
      ..linkedNotes = (prefs.getStringList('shared_notes_${uid}_$id') ?? [])
          .toSet();
  }

  static Future<Spaces> load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final store = SpaceStore(uid, prefs);
    RowData data;
    bool offline = false;
    try {
      data = await call('list').timeout(const Duration(seconds: 12));
    } catch (e) {
      if (!networkFailure(e)) rethrow;
      final cached = store.offlineList();
      if (cached == null) rethrow;
      data = cached;
      offline = true;
    }
    if (client.auth.currentUser?.id != uid) throw StateError('Sesión cambiada');
    final s = Spaces(
      uid,
      data,
      (prefs.getStringList('hidden_spaces_$uid') ?? []).toSet(),
    );
    s.offline = offline;
    if (!offline) {
      try {
        await Future.wait(
          s.calendars.where((c) => c['level'] == 2 && c['legacy'] != true).map((
            c,
          ) async {
            c['mask'] = 0;
            c['mask'] = await spaceTool(
              c['id'],
              'mask',
            ).timeout(const Duration(seconds: 10)) as int;
          }),
        );
        if (!store.active) throw StateError('Sesión cambiada');
        await store.remember(s.calendars);
      } catch (_) {
        s.cacheError = true;
      }
    }
    for (final c in s.calendars) {
      c.addAll(store.decorate(c));
    }
    if (!offline && (store.pending.isNotEmpty || store.links.isNotEmpty)) {
      try {
        await store.flush(s);
      } catch (_) {
        s.cacheError = true;
      }
    }
    final legacy = s.calendars.where((c) => c['legacy'] == true).firstOrNull;
    if (legacy != null) {
      final mask = [legacy['id'] as String, legacy['name'] as String];
      final key = 'legacy_mask_$uid';
      final old = prefs.getStringList(key);
      if (old?.firstOrNull != mask.first || old?.lastOrNull != mask.last) {
        await prefs.setStringList(key, mask);
      }
      s.linkedNotes =
          (prefs.getStringList('shared_notes_${uid}_${legacy['id']}') ?? [])
              .toSet();
    }
    return s;
  }

  Future<void> visible(String id, bool show) async {
    final prefs = await SharedPreferences.getInstance();
    final updated = Set<String>.of(hidden);
    if (show) {
      updated.remove(id);
    } else {
      updated.add(id);
    }
    await prefs.setStringList('hidden_spaces_$uid', updated.toList());
  }

  Iterable<RowData> get writable =>
      calendars.where((c) => spaceAllows(c, 1) && c['legacy'] != true);
  String? get hiddenLegacy => calendars
      .where((c) => c['legacy'] == true && hidden.contains(c['id']))
      .firstOrNull?['name'];
  // The monthly window cannot see shift types used only in other months.
  // Read only the fields required by the catalog, without notes or dates.
  Future<Map<String, TurnoType>> invitedTypes(
    String id, {
    required bool Function() active,
    SupabaseClient? connection,
  }) async {
    final catalog = <String, TurnoType>{};
    final calendar = calendars
        .where((c) => c['id'] == id && c['level'] != 3 && !hidden.contains(id))
        .firstOrNull;
    if (calendar == null) return catalog;
    String? last;
    while (active()) {
      var query = (connection ?? client)
          .from('shared_calendar_shifts')
          .select('sync_key,title,description,start_hour,end_hour,color')
          .eq('calendar_id', id)
          .eq('is_deleted', false);
      if (last != null) query = query.gt('sync_key', last);
      final page = await query.order('sync_key').limit(250);
      for (final row in page) {
        final type = receivedType(row, calendar['color']);
        if (type != null) {
          catalog.putIfAbsent(bindingKey(uid, id, type), () => type);
        }
      }
      if (page.isEmpty) break;
      last = page.last['sync_key'] as String;
    }
    return active() ? catalog : {};
  }

  Future<List<CloudEvent>> month(
    DateTime d, {
    SupabaseClient? connection,
    DateTime? from,
    DateTime? until,
  }) async {
    final ids = calendars
        .where((c) => !hidden.contains(c['id']) && c['legacy'] != true)
        .map((c) => c['id'] as String)
        .toList();
    if (ids.isEmpty) return [];
    final lo = civil(from ?? DateTime(d.year, d.month - 1)),
        hi = civil(until ?? DateTime(d.year, d.month + 2));
    Future<List<CloudEvent>> read(bool note) async {
      final col = note ? 'note_date' : 'shift_date';
      final result = <CloudEvent>[];
      final byId = {for (final c in calendars) c['id'] as String: c};
      // Una página por grupo en el caso normal. Si se llena, continuar por
      // clave dentro del último calendario, sin interpolar claves en filtros OR.
      for (final batch in calendarBatches(ids)) {
        var remaining = batch;
        String? last;
        while (remaining.isNotEmpty) {
          final slice = last == null ? remaining : [remaining.first];
          var query = (connection ?? client)
              .from(note ? 'shared_calendar_notes' : 'shared_calendar_shifts')
              .select()
              .inFilter('calendar_id', slice)
              .eq('is_deleted', false)
              .gte(col, lo)
              .lt(col, hi);
          if (last != null) query = query.gt('sync_key', last);
          final response = await query
              .order('calendar_id')
              .order('sync_key')
              .limit(250)
              .count(CountOption.exact);
          final page = response.data;
          result.addAll(
            page.map((r) => CloudEvent(byId[r['calendar_id']]!, r, note)),
          );
          if (page.isEmpty || page.length >= response.count) {
            remaining = remaining.sublist(slice.length);
            last = null;
          } else {
            final pos = remaining.indexOf(page.last['calendar_id'] as String);
            remaining = remaining.sublist(pos);
            last = page.last['sync_key'] as String;
          }
        }
      }
      return result;
    }

    return (await Future.wait([read(false), read(true)]))
        .expand((l) => l)
        .toList()
      ..sort((a, b) => a.time.compareTo(b.time));
  }
}

class CloudEvent {
  final RowData calendar, row;
  final bool note;
  final ShiftBinding? binding;
  final String? personalColor;
  CloudEvent(
    this.calendar,
    this.row,
    this.note, {
    this.binding,
    this.personalColor,
  });
  String get displayHex =>
      (note ? null : shiftHex(personalColor) ?? shiftHex(row['color'])) ??
      shiftHex(calendar['color']) ??
      'ff607d8b';
  Color get displayColor => Color(int.parse(displayHex, radix: 16));
  CloudEvent withLocalType(TurnoType? type) {
    if (note || binding == null || type?.id != binding!.id) return this;
    final color = shiftHex(type?.color);
    // A pre-existing personal palette must not hide the sender's colours.
    final override =
        color != binding!.original || shiftHex(row['color']) == null
        ? color
        : null;
    return CloudEvent(
      calendar,
      row,
      note,
      binding: binding,
      personalColor: override,
    );
  }

  String get day => row[note ? 'note_date' : 'shift_date'];
  String get time => note
      ? (row['start_time_ms'] == null
            ? ''
            : DateTime.fromMillisecondsSinceEpoch(row['start_time_ms'])
                  .toIso8601String()
                  .substring(11, 16))
      : (row['start_hour'] ?? '');
  String get title => row['title'] ?? (note ? 'Nota' : 'Turno');
  Future<void> remove() async {
    await writeShared('tombstone_shared_calendar_${note ? 'note' : 'shift'}', {
      'p_calendar_id': calendar['id'],
      'p_sync_key': row['sync_key'],
      'p_expected_revision': row['revision'],
    }, uid: calendar['_uid'] ?? Spaces.client.auth.currentUser!.id);
  }
}

/// No mantener consultas periódicas en segundo plano. Al volver se actualizan
/// permisos y eventos antes de iniciar el siguiente intervalo.
VoidCallback scheduleSpaceRefresh(VoidCallback refresh) {
  Timer? timer;
  void onState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (timer == null) refresh();
    } else if (state != AppLifecycleState.inactive) {
      timer?.cancel();
      timer = null;
    }
  }

  final listener = AppLifecycleListener(onStateChange: onState);
  final state = WidgetsBinding.instance.lifecycleState;
  if (state == null ||
      state == AppLifecycleState.resumed ||
      state == AppLifecycleState.inactive) {
    timer = Timer(const Duration(minutes: 1), refresh);
  }
  return () {
    timer?.cancel();
    listener.dispose();
  };
}

final spacesProvider = FutureProvider.autoDispose<Spaces?>((ref) async {
  final user = ref.watch(authUserProvider).asData?.value;
  if (user == null) return null;
  final stop = scheduleSpaceRefresh(ref.invalidateSelf);
  ref.onDispose(stop);
  return Spaces.load(user.id);
});
final activeSpacesProvider = Provider.autoDispose<Spaces?>((ref) {
  final uid = ref.watch(authUserProvider).asData?.value?.id;
  final state = ref.watch(spacesProvider);
  final spaces = state.hasError ? null : state.value;
  return spaces?.uid == uid ? spaces : null;
});
// Local-only filtering, independent of the remote list and its permissions.
final localVisibilityProvider = Provider.autoDispose<Spaces?>((ref) {
  final live = ref.watch(activeSpacesProvider);
  if (live != null && live.calendars.any((c) => c['legacy'] == true)) {
    return live;
  }
  final prefs = Spaces.visibilityStore;
  if (prefs == null) return live;
  final auth = ref.watch(authUserProvider);
  final uid =
      auth.value?.id ??
      (supabaseInitialized
          ? Spaces.client.auth.currentUser?.id
          : prefs.getString('calendar_cached_uid'));
  if (uid == null) return live;
  return Spaces.offlineMask(prefs, uid) ?? live;
});

/// Únicamente la última ventana de la misma sesión de permisos.
/// Una invalidación del mismo mes fuerza lectura completa tras editar.
class CloudWindow {
  DateTime? _center;
  List<CloudEvent> _last = const [];
  int _ticket = 0;
  Future<List<CloudEvent>> read(
    DateTime center,
    Future<List<CloudEvent>> Function(DateTime, DateTime) fetch,
  ) async {
    final ticket = ++_ticket;
    final previous = _center;
    final delta = previous == null
        ? 0
        : (center.year - previous.year) * 12 + center.month - previous.month;
    final lo = DateTime(center.year, center.month - 1),
        hi = DateTime(center.year, center.month + 2);
    final keep = delta.abs() == 1
        ? _last
              .where(
                (e) =>
                    e.day.compareTo(civil(lo)) >= 0 &&
                    e.day.compareTo(civil(hi)) < 0,
              )
              .toList()
        : <CloudEvent>[];
    try {
      final rows = await fetch(
        delta == 1 ? DateTime(center.year, center.month + 1) : lo,
        delta == -1 ? center : hi,
      );
      final latest = <(bool, Object?, Object?), CloudEvent>{};
      for (final e in [...keep, ...rows]) {
        latest[(e.note, e.calendar['id'], e.row['sync_key'])] = e;
      }
      final result = latest.values.toList()
        ..sort((a, b) => a.time.compareTo(b.time));
      if (ticket == _ticket) {
        _center = center;
        _last = result;
      }
      return result;
    } catch (_) {
      if (ticket == _ticket) {
        _center = null;
        _last = const [];
      }
      rethrow;
    }
  }
}

// Keep backfill independent of month navigation and the one-minute refresh.
final _invitedCatalog = FutureProvider.autoDispose
    .family<void, (String, String)>((ref, account) async {
      final (uid, id) = account;
      final spaces = ref.read(activeSpacesProvider);
      if (spaces == null || spaces.uid != uid) return;
      bool active() => ref.mounted && Spaces.client.auth.currentUser?.id == uid;
      final types = await spaces.invitedTypes(id, active: active);
      if (types.isNotEmpty && active()) {
        await CalendarioDB.db.ensureSharedTypes(types, stillActive: active);
      }
    });

final cloudMonthProvider = FutureProvider.autoDispose<List<CloudEvent>>((
  ref,
) async {
  final s = ref.watch(activeSpacesProvider);
  final date = ref.watch(
    focusedMonthProvider.select((d) => DateTime(d.year, d.month)),
  );
  if (s == null) return [];
  if (!s.offline) {
    for (final calendar in s.calendars) {
      final id = calendar['id'] as String;
      if (calendar['level'] != 3 && !s.hidden.contains(id)) {
        ref.listen(_invitedCatalog((s.uid, id)), (_, _) {});
      }
    }
  }
  final events = await s.syncedMonth(date);
  bool active() => ref.mounted && Spaces.client.auth.currentUser?.id == s.uid;
  if (!ref.mounted) return [];
  final catalog = <String, TurnoType>{};
  final keys = <CloudEvent, String>{};
  for (final e in events) {
    if (e.note || e.calendar['level'] == 3) continue;
    final type = receivedType(e.row, e.calendar['color']);
    if (type == null) continue;
    final key = bindingKey(s.uid, e.calendar['id'] as String, type);
    keys[e] = key;
    catalog.putIfAbsent(key, () => type);
  }
  if (catalog.isEmpty) return events;
  try {
    final result = await CalendarioDB.db.ensureSharedTypes(
      catalog,
      stillActive: active,
    );
    if (!ref.mounted) return [];

    return [
      for (final e in events)
        if (keys.containsKey(e))
          CloudEvent(e.calendar, e.row, false, binding: result.links[keys[e]])
        else
          e,
    ];
  } catch (_) {
    // Local storage can be temporarily unavailable. Retry on the next refresh.
    debugPrint(
      'No se pudo actualizar el catálogo local de turnos compartidos.',
    );
    return events;
  }
});
final cloudEventsProvider = Provider.autoDispose<List<CloudEvent>>((ref) {
  final uid = ref.watch(authUserProvider).asData?.value?.id;
  if (uid != null) ref.watch(liveSpacesProvider(uid));
  final s = ref.watch(activeSpacesProvider);
  final state = ref.watch(cloudMonthProvider);
  if (s == null || state.hasError) return [];
  final visibleIds = {
    for (final c in s.calendars)
      if (!s.hidden.contains(c['id'])) c['id'],
  };
  final events = state.asData?.value ?? const <CloudEvent>[];
  final local = events.any((e) => e.binding != null)
      ? ref.watch(turnoTypesProvider).value ?? const <TurnoType>[]
      : const <TurnoType>[];
  final byId = {for (final t in local) t.id: t};
  return [
    for (final e in events)
      if (visibleIds.contains(e.calendar['id']))
        e.withLocalType(byId[e.binding?.id]),
  ];
});

final widgetVisibilityProvider = Provider.autoDispose<void>((ref) {
  final spaces = ref.watch(localVisibilityProvider);
  final prefs = Spaces.visibilityStore;
  if (prefs == null) return;
  final name = spaces?.hiddenLegacy;
  final data = jsonEncode({
    'hidden': name,
    'linked': name == null ? [] : spaces!.linkedNotes.toList(),
  });
  const key = 'widget_visibility';
  if (prefs.getString(key) != data) {
    unawaited(_storeWidgetFilter(prefs, key, data));
  }
});

Future<void> _storeWidgetFilter(
  SharedPreferences prefs,
  String key,
  String data,
) async {
  try {
    if (await prefs.setString(key, data)) AndroidCalendar.instance.refresh();
  } catch (_) {
    debugPrint('No se pudo actualizar el filtro de widgets.');
  }
}
