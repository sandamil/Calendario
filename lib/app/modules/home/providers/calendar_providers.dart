import '../utils/civil_day.dart';
import '../../notas/services/recurrence_service.dart';

import 'dart:async';

import '../../sync/services/sync_events.dart';

import 'package:table_calendar/table_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/data/model/turno_type.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';

List<CuadranteDay> indexedShifts(
  DateTime day,
  Map<DateTime, List<CuadranteDay>> map,
) => map[civilDay(day)] ?? const <CuadranteDay>[];

List<CuadranteDay> getTurnosOfDayFromMap(
  DateTime day,
  Map<DateTime, List<CuadranteDay>> mapa,
) {
  // Los registros normales usan medianoche local. Admitir también claves antiguas con hora.
  final civil = DateTime(day.year, day.month, day.day);
  final found = mapa[civil] ?? mapa[DateTime.utc(day.year, day.month, day.day)];
  if (found != null) return found;
  for (final entry in mapa.entries) {
    if (isSameDay(entry.key, day)) return entry.value;
  }
  return <CuadranteDay>[];
}

enum CalendarViewMode { month, week, agenda }

class CalendarViewModeNotifier extends Notifier<CalendarViewMode> {
  @override
  CalendarViewMode build() => CalendarViewMode.month;

  void setMode(CalendarViewMode mode) => state = mode;
}

final calendarViewModeProvider =
    NotifierProvider<CalendarViewModeNotifier, CalendarViewMode>(
      CalendarViewModeNotifier.new,
    );

class FocusedMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => calendarDay(DateTime.now());

  void setMonth(DateTime month) => setFocusedDay(month);
  void setFocusedDay(DateTime day) {
    final next = calendarDay(day);
    if (state != next) state = next;
  }
}

final focusedMonthProvider = NotifierProvider<FocusedMonthNotifier, DateTime>(
  FocusedMonthNotifier.new,
);

class SelectedDayNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void setSelectedDay(DateTime? day) {
    final next = day == null ? null : calendarDay(day);
    if (state != next) state = next;
  }

  void clear() => state = null;
}

final selectedDayProvider = NotifierProvider<SelectedDayNotifier, DateTime?>(
  SelectedDayNotifier.new,
);

class CuadranteMapNotifier extends Notifier<Map<DateTime, List<CuadranteDay>>> {
  @override
  Map<DateTime, List<CuadranteDay>> build() {
    final subscription = SyncEvents.instance.changes.listen((_) {
      unawaited(reload());
    });
    ref.onDispose(() => unawaited(subscription.cancel()));
    return <DateTime, List<CuadranteDay>>{};
  }

  Map<DateTime, List<CuadranteDay>> _agrupar(List<CuadranteDay> turnos) {
    final nuevoMapa = <DateTime, List<CuadranteDay>>{};
    for (final turno in turnos) {
      final fecha = civilDay(turno.dateTime!);
      nuevoMapa.putIfAbsent(fecha, () => <CuadranteDay>[]);
      nuevoMapa[fecha]!.add(turno);
    }
    return nuevoMapa;
  }

  void setMap(Map<DateTime, List<CuadranteDay>> mapa) {
    final next = <DateTime, List<CuadranteDay>>{};
    for (final e in mapa.entries) {
      (next[civilDay(e.key)] ??= []).addAll(e.value);
    }
    state = next;
  }

  Future<void> reload() async {
    final turnos = await CalendarioDB.db.getCuadranteList();
    state = _agrupar(turnos);
  }
}

final cuadranteMapProvider =
    NotifierProvider<CuadranteMapNotifier, Map<DateTime, List<CuadranteDay>>>(
      CuadranteMapNotifier.new,
    );

class NotasNotifier extends Notifier<List<Task>> {
  @override
  List<Task> build() {
    final subscription = SyncEvents.instance.changes.listen((_) {
      unawaited(reload());
    });
    ref.onDispose(() => unawaited(subscription.cancel()));
    return <Task>[];
  }

  Future<void> reload() async {
    state = await NotasDB.instance.getNotesFromDB();
  }

  List<Task> getNotasOfDay(DateTime day) {
    return RecurrenceService.expandAll(
      state,
      DateTime(day.year, day.month, day.day),
      DateTime(day.year, day.month, day.day + 1),
    );
  }

  bool hasEvent(DateTime day) => getNotasOfDay(day).isNotEmpty;
}

final notasProvider = NotifierProvider<NotasNotifier, List<Task>>(
  NotasNotifier.new,
);

class SelectedDayTurnosNotifier extends Notifier<List<CuadranteDay>> {
  @override
  List<CuadranteDay> build() => <CuadranteDay>[];

  void setTurnos(List<CuadranteDay> turnos) {
    state = List<CuadranteDay>.of(turnos);
  }

  void clear() => state = <CuadranteDay>[];
}

final selectedDayTurnosProvider =
    NotifierProvider<SelectedDayTurnosNotifier, List<CuadranteDay>>(
      SelectedDayTurnosNotifier.new,
    );

class TurnoTypesNotifier extends AsyncNotifier<List<TurnoType>> {
  @override
  Future<List<TurnoType>> build() async {
    final changes = SyncEvents.instance.newShiftTypes.listen(
      (_) => ref.invalidateSelf(),
    );
    ref.onDispose(() => unawaited(changes.cancel()));
    return CalendarioDB.db.getTypeModels();
  }

  Future<void> addTurno(TurnoType turno) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final id = await CalendarioDB.db.addTypeModel(turno);
      if (id < 0) {
        throw StateError(
          'La base de datos ha rechazado la inserción del tipo de turno.',
        );
      }

      final turnos = await CalendarioDB.db.getTypeModels();
      if (!turnos.any((item) => item.id == id)) {
        throw StateError(
          'No se ha podido confirmar la inserción del tipo de turno.',
        );
      }
      return turnos;
    });
  }

  Future<void> deleteById(int id) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await CalendarioDB.db.deleteTypeId(id);
      final turnos = await CalendarioDB.db.getTypeModels();
      if (turnos.any((item) => item.id == id)) {
        throw StateError(
          'No se ha podido confirmar la eliminación del tipo de turno.',
        );
      }
      return turnos;
    });
  }

  Future<void> updateTurno(TurnoType turno) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final id = turno.id;
      if (id == null) {
        throw ArgumentError(
          'No se puede editar un tipo de turno sin identificador.',
        );
      }

      final anterior = await CalendarioDB.db.fetchTurnoType(id);
      if (anterior == null) {
        throw StateError(
          'El tipo de turno que se intenta editar ya no existe.',
        );
      }

      await CalendarioDB.db.updateTurno(turno);
      final actualizado = await CalendarioDB.db.fetchTurnoType(id);

      if (actualizado == null ||
          actualizado.title != turno.title ||
          actualizado.description != turno.description ||
          actualizado.startHour != turno.startHour ||
          actualizado.endHour != turno.endHour ||
          actualizado.color != turno.color ||
          actualizado.reminderEnabled != turno.reminderEnabled ||
          actualizado.reminderMinutesBefore != turno.reminderMinutesBefore ||
          actualizado.reminderMode != turno.reminderMode) {
        throw StateError(
          'No se ha podido confirmar la actualización del tipo de turno.',
        );
      }

      return CalendarioDB.db.getTypeModels();
    });
  }

  Future<void> reload() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => CalendarioDB.db.getTypeModels());
  }
}

final turnoTypesProvider =
    AsyncNotifierProvider<TurnoTypesNotifier, List<TurnoType>>(
      TurnoTypesNotifier.new,
    );

final cuadranteNamesProvider = FutureProvider<List<String>>((ref) async {
  final cuadrantes = await CalendarioDB.db.getCuadranteList();
  final nombres = <String>[];

  for (final cuadrante in cuadrantes) {
    final nombre = cuadrante.cuadranteName;
    if (nombre != null && nombre.isNotEmpty && !nombres.contains(nombre)) {
      nombres.add(nombre);
    }
  }

  await MySharedPref.setCuadrantesList(nombres);
  return List<String>.unmodifiable(nombres);
});
