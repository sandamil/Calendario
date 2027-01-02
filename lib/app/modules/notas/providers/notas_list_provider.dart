import '../../../data/local/note_actions.dart';
import '../../../../config/supabase_config.dart';
import '../../sync/services/supabase_sync_service.dart';
import '../services/android_calendar.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:calendario2/app/modules/notas/services/notificaciones_service.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/modules/notas/services/recurrence_service.dart';
import 'package:calendario2/app/modules/sync/services/sync_events.dart';

const Object _sinCambio = Object();

class NotasListState {
  final List<Task> notas;
  final List<CategoriaNota> categorias;
  final String busqueda;
  final bool soloImportantes;

  /// null = todas; '' = sin categoría; otro valor = ese nombre.
  final String? categoriaFiltro;
  final bool tutorialVisible;

  const NotasListState({
    this.notas = const [],
    this.categorias = const [],
    this.busqueda = '',
    this.soloImportantes = false,
    this.categoriaFiltro,
    this.tutorialVisible = false,
  });

  List<Task> get notasFiltradas {
    final query = busqueda.trim().toLowerCase();

    final resultado = notas.where((nota) {
      if (soloImportantes && nota.isImportant != true) {
        return false;
      }

      final filtroCategoria = categoriaFiltro;
      if (filtroCategoria != null) {
        if (filtroCategoria.isEmpty) {
          if (nota.categorias.isNotEmpty) return false;
        } else if (!nota.categorias.contains(filtroCategoria)) {
          return false;
        }
      }

      if (query.isNotEmpty) {
        final titulo = (nota.title ?? '').toLowerCase();
        if (!titulo.contains(query)) return false;
      }

      return true;
    }).toList();

    final now = DateTime.now();
    final dates = <Task, int>{};
    int effectiveStart(Task task) => dates.putIfAbsent(
      task,
      () =>
          RecurrenceService.nextOccurrenceStart(
            task,
            now,
          )?.millisecondsSinceEpoch ??
          task.startTimeMilliseconds ??
          0,
    );
    resultado.sort((a, b) {
      // Pendientes primero; dentro de cada grupo, por próxima ocurrencia.
      final completedOrder = (a.isCompleted ? 1 : 0).compareTo(
        b.isCompleted ? 1 : 0,
      );
      if (completedOrder != 0) return completedOrder;
      return effectiveStart(b).compareTo(effectiveStart(a));
    });

    return resultado;
  }

  NotasListState copyWith({
    List<Task>? notas,
    List<CategoriaNota>? categorias,
    String? busqueda,
    bool? soloImportantes,
    Object? categoriaFiltro = _sinCambio,
    bool? tutorialVisible,
  }) {
    return NotasListState(
      notas: notas ?? this.notas,
      categorias: categorias ?? this.categorias,
      busqueda: busqueda ?? this.busqueda,
      soloImportantes: soloImportantes ?? this.soloImportantes,
      categoriaFiltro: identical(categoriaFiltro, _sinCambio)
          ? this.categoriaFiltro
          : categoriaFiltro as String?,
      tutorialVisible: tutorialVisible ?? this.tutorialVisible,
    );
  }
}

/// Cambia el estado completado de una nota en [db] y lo verifica.
Future<Task> toggleNotaCompletadaEnBD(NotasDB db, Task nota) async {
  Task objetivo = nota;
  final id = nota.id;
  if (id != null) {
    try {
      objetivo = await db.select(id);
    } catch (_) {
      // La nota no está en BD (o no se pudo leer): se usa la recibida.
      objetivo = nota;
    }
  }
  objetivo.isCompleted = !objetivo.isCompleted;
  await db.update(objetivo);
  if (id != null) {
    final verify = await db.select(id);
    if (verify.isCompleted != objetivo.isCompleted) {
      throw StateError(
        'No se pudo guardar el estado completado de la nota $id',
      );
    }
    return verify;
  }
  return objetivo;
}

class NotasListNotifier extends Notifier<NotasListState> {
  @override
  NotasListState build() {
    final subscription = SyncEvents.instance.changes.listen((_) {
      unawaited(reload());
    });
    ref.onDispose(() => unawaited(subscription.cancel()));
    return const NotasListState();
  }

  Future<void> reload() async {
    final notas = await NotasDB.instance.getNotesFromDB();
    final categorias = await NotasDB.instance.getCategorias();
    state = state.copyWith(
      notas: List<Task>.unmodifiable(notas),
      categorias: categorias,
    );
  }

  void setCategoriaFiltro(String? filtro) {
    state = state.copyWith(categoriaFiltro: filtro);
  }

  Future<void> actualizarNota(Task nota) async {
    // Si falla la escritura en SQLite, el error se propaga.
    await NotasDB.instance.update(nota);
    await _recargarListas(nota.id);
  }

  /// Recarga lista de notas y calendario tras una escritura ya guardada;
  /// los fallos de refresco se registran sin ocultar la escritura.
  Future<void> _recargarListas(int? notaId) async {
    try {
      await reload();
    } catch (error, stackTrace) {
      debugPrint(
        'La nota $notaId se actualizó, pero falló la recarga de la lista: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    }

    try {
      await ref.read(notasProvider.notifier).reload();
    } catch (error, stackTrace) {
      debugPrint(
        'La nota $notaId se actualizó, pero falló la recarga del calendario: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> toggleCompletada(Task nota) async {
    // Se lee la nota real de la BD (la recibida puede ser una copia de una
    // ocurrencia recurrente o tener el estado desactualizado), se cambia
    // el estado y se verifica que quedó guardado antes de refrescar.
    final guardada = await toggleNotaCompletadaEnBD(NotasDB.instance, nota);
    nota.isCompleted = guardada.isCompleted;
    if (guardada.isAlarmaCreated == true) {
      await AndroidCalendar.instance.recover();
    }
    await _recargarListas(nota.id);
  }

  Future<void> eliminarNota(Task note) async {
    final id = note.id!;
    await NotasDB.instance.moveToBin(note, noteBinOwner());
    try {
      await NotificacionesService.instance.cancelar(note.idAlarma ?? id);
    } catch (_) {
      await AndroidCalendar.instance.recover();
    }
    await _recargarListas(id);
  }

  void limpiarFiltros() {
    state = state.copyWith(
      busqueda: '',
      soloImportantes: false,
      categoriaFiltro: null,
    );
  }

  void setBusqueda(String value) {
    state = state.copyWith(busqueda: value);
  }

  void limpiarBusqueda() {
    state = state.copyWith(busqueda: '');
  }

  void toggleSoloImportantes() {
    state = state.copyWith(soloImportantes: !state.soloImportantes);
  }

  void setTutorialVisible(bool visible) {
    state = state.copyWith(tutorialVisible: visible);
  }
}

final notasListProvider = NotifierProvider<NotasListNotifier, NotasListState>(
  NotasListNotifier.new,
);

String noteBinOwner() => supabaseInitialized
    ? SupabaseSyncService.instance.currentUser?.id ?? 'local'
    : 'local';
