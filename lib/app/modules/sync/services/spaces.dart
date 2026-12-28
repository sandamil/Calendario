import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../providers/auth_provider.dart';
import '../../home/providers/calendar_providers.dart';

typedef RowData = Map<String, dynamic>;
List<RowData> rows(dynamic list) => (list as List? ?? []).cast<RowData>();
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

class Spaces {
  final String uid;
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
  static Future<Spaces> load(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final data = await call('list');
    if (client.auth.currentUser?.id != uid) throw StateError('Sesión cambiada');
    final s = Spaces(
      uid,
      data,
      (prefs.getStringList('hidden_spaces_$uid') ?? []).toSet(),
    );
    final legacy = s.calendars.where((c) => c['legacy'] == true).firstOrNull;
    if (legacy != null) {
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
      calendars.where((c) => c['level'] >= 2 && c['legacy'] != true);
  String? get hiddenLegacy => calendars
      .where((c) => c['legacy'] == true && hidden.contains(c['id']))
      .firstOrNull?['name'];
  Future<List<CloudEvent>> month(DateTime d) async {
    final ids = calendars
        .where((c) => !hidden.contains(c['id']) && c['legacy'] != true)
        .map((c) => c['id'] as String)
        .toList();
    if (ids.isEmpty) return [];
    final lo = civil(DateTime(d.year, d.month - 1)),
        hi = civil(DateTime(d.year, d.month + 2));
    Future<List<CloudEvent>> read(bool note) async {
      final col = note ? 'note_date' : 'shift_date';
      final result = <CloudEvent>[];
      for (final id in ids) {
        final c = calendars.firstWhere((e) => e['id'] == id);
        String? last;
        while (true) {
          var query = client
              .from(note ? 'shared_calendar_notes' : 'shared_calendar_shifts')
              .select()
              .eq('calendar_id', id)
              .eq('is_deleted', false)
              .gte(col, lo)
              .lt(col, hi);
          if (last != null) query = query.gt('sync_key', last);
          final response = await query
              .order('sync_key')
              .limit(250)
              .count(CountOption.exact);
          final page = response.data;
          if (page.isEmpty) break;
          result.addAll(page.map((r) => CloudEvent(c, r, note)));
          if (page.length >= response.count) break;
          last = page.last['sync_key'];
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
  CloudEvent(this.calendar, this.row, this.note);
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
    await Spaces.client.rpc(
      'tombstone_shared_calendar_${note ? 'note' : 'shift'}',
      params: {
        'p_calendar_id': calendar['id'],
        'p_sync_key': row['sync_key'],
        'p_expected_revision': row['revision'],
      },
    );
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
final cloudMonthProvider = FutureProvider.autoDispose<List<CloudEvent>>((
  ref,
) async {
  final s = ref.watch(activeSpacesProvider);
  final date = ref.watch(
    focusedMonthProvider.select((d) => DateTime(d.year, d.month)),
  );
  if (s == null) return [];
  return s.month(date);
});
final cloudEventsProvider = Provider.autoDispose<List<CloudEvent>>((ref) {
  final s = ref.watch(activeSpacesProvider);
  final state = ref.watch(cloudMonthProvider);
  if (s == null || state.hasError) return [];
  final visibleIds = {
    for (final c in s.calendars)
      if (!s.hidden.contains(c['id'])) c['id'],
  };
  return (state.value ?? <CloudEvent>[])
      .where((e) => visibleIds.contains(e.calendar['id']))
      .toList();
});
