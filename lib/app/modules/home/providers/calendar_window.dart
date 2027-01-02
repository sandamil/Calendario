import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/model/cuadrante_day.dart';
import '../../../data/model/task_model.dart';
import '../../notas/services/recurrence_service.dart';
import '../../sync/services/spaces.dart';
import '../utils/civil_day.dart';
import 'calendar_providers.dart';

/// Una fecha sin hora por registro simple. Solo se expanden las series.
class NoteIndex {
  final byDay = <DateTime, List<Task>>{};
  final series = <Task>[];
  NoteIndex(Iterable<Task> notes) {
    for (final note in notes) {
      if (note.startTimeMilliseconds == null) continue;
      if (RecurrenceService.isRecurring(note)) {
        series.add(note);
        continue;
      }
      final day = civilDay(
        DateTime.fromMillisecondsSinceEpoch(note.startTimeMilliseconds!),
      );
      (byDay[day] ??= []).add(note);
    }
  }
  Map<DateTime, List<Task>> between(
    DateTime start,
    DateTime end,
    Spaces? mask,
  ) {
    final result = <DateTime, List<Task>>{};
    void include(Task t) {
      if (mask?.showNote(t.syncKey, t.syncRevision) == false) return;
      final day = civilDay(
        DateTime.fromMillisecondsSinceEpoch(t.startTimeMilliseconds!),
      );
      (result[day] ??= []).add(t);
    }

    for (var d = start; d.isBefore(end); d = civilDay(d, 1)) {
      byDay[d]?.forEach(include);
    }
    RecurrenceService.expandAll(series, start, end).forEach(include);
    for (final tasks in result.values) {
      tasks.sort(
        (a, b) => a.startTimeMilliseconds!.compareTo(b.startTimeMilliseconds!),
      );
    }
    return result;
  }
}

final noteIndexProvider = Provider.autoDispose(
  (ref) => NoteIndex(ref.watch(notasProvider)),
);
final visibleMonthProvider = Provider.autoDispose(
  (ref) =>
      ref.watch(focusedMonthProvider.select((d) => DateTime(d.year, d.month))),
);

// Filtros de la sesión. No alteran registros ni permisos de sincronización.
class HiddenWork extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};
  void toggle(String name) {
    state = state.contains(name)
        ? ({...state}..remove(name))
        : {...state, name};
  }
}

final hiddenWorkProvider = NotifierProvider<HiddenWork, Set<String>>(
  HiddenWork.new,
);
final visibleNotesProvider = Provider.autoDispose((ref) {
  if (ref.watch(hiddenWorkProvider).contains("notes")) {
    return const <DateTime, List<Task>>{};
  }
  final d = ref.watch(visibleMonthProvider);
  final mask = ref.watch(
    localVisibilityProvider.select((s) => s?.hiddenLegacy == null ? null : s),
  );
  return ref
      .watch(noteIndexProvider)
      .between(
        DateTime(d.year, d.month - 1),
        DateTime(d.year, d.month + 2),
        mask,
      );
});
bool showsLocalShift(CuadranteDay day, Set<String> hidden, String? legacy) =>
    !hidden.contains('job/${day.cuadranteName ?? ""}') &&
    (legacy == null || legacy != day.cuadranteName);

final visibleShiftsProvider = Provider.autoDispose((ref) {
  final d = ref.watch(visibleMonthProvider);
  final map = ref.watch(cuadranteMapProvider);
  final off = ref.watch(hiddenWorkProvider);
  final hidden = ref.watch(
    localVisibilityProvider.select((s) => s?.hiddenLegacy),
  );
  final end = DateTime(d.year, d.month + 2);
  final result = <DateTime, List<CuadranteDay>>{};
  for (
    var day = DateTime(d.year, d.month - 1);
    day.isBefore(end);
    day = civilDay(day, 1)
  ) {
    final list = map[day] ?? map[DateTime.utc(day.year, day.month, day.day)];
    if (list == null) continue;
    final filtered = list.where((t) => showsLocalShift(t, off, hidden)).toList()
      ..sort((a, b) => (a.startHour ?? '').compareTo(b.startHour ?? ''));
    if (filtered.isNotEmpty) result[day] = filtered;
  }
  return result;
});
final sharedDaysProvider = Provider.autoDispose((ref) {
  final result = <DateTime, List<CloudEvent>>{};
  for (final e in ref.watch(cloudEventsProvider)) {
    (result[DateTime.parse(e.day)] ??= []).add(e);
  }
  return result;
});
