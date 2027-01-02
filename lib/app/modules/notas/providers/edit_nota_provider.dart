import 'note_editor.dart';
import '../../../data/local/note_actions.dart';

import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/config/util/date_utils.dart';
import 'package:calendario2/app/modules/notas/services/notificaciones_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:calendario2/app/modules/notas/services/location_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const Object _noCoordinateChange = Object();

class EditNotaState implements NoteDraft {
  final Task? currentNote;
  @override
  final DateTime startTime;
  @override
  final DateTime endTime;
  @override
  final bool isImportant;
  @override
  final String notificationMode;
  @override
  final bool alarmaCreada;
  @override
  final String recurrence;
  @override
  final List<String> categorias;
  @override
  final double? latitude;
  @override
  final double? longitude;
  @override
  final DateTime alarmTime;
  final String alarmaHora;
  final String alarmaActivadaString;
  final bool loading;

  const EditNotaState({
    this.currentNote,
    required this.startTime,
    required this.endTime,
    required this.isImportant,
    required this.notificationMode,
    required this.alarmaCreada,
    required this.alarmTime,
    this.recurrence = '',
    this.categorias = const [],
    this.latitude,
    this.longitude,
    required this.alarmaHora,
    required this.alarmaActivadaString,
    required this.loading,
  });

  EditNotaState copyWith({
    Task? currentNote,
    DateTime? startTime,
    DateTime? endTime,
    bool? isImportant,
    String? notificationMode,
    bool? alarmaCreada,
    String? recurrence,
    List<String>? categorias,
    Object? latitude = _noCoordinateChange,
    Object? longitude = _noCoordinateChange,
    DateTime? alarmTime,
    String? alarmaHora,
    String? alarmaActivadaString,
    bool? loading,
  }) {
    return EditNotaState(
      currentNote: currentNote ?? this.currentNote,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      isImportant: isImportant ?? this.isImportant,
      notificationMode: notificationMode ?? this.notificationMode,
      alarmaCreada: alarmaCreada ?? this.alarmaCreada,
      recurrence: recurrence ?? this.recurrence,
      categorias: categorias ?? this.categorias,
      latitude: identical(latitude, _noCoordinateChange)
          ? this.latitude
          : latitude as double?,
      longitude: identical(longitude, _noCoordinateChange)
          ? this.longitude
          : longitude as double?,
      alarmTime: alarmTime ?? this.alarmTime,
      alarmaHora: alarmaHora ?? this.alarmaHora,
      alarmaActivadaString: alarmaActivadaString ?? this.alarmaActivadaString,
      loading: loading ?? this.loading,
    );
  }
}

class EditNotaNotifier extends Notifier<EditNotaState> implements NoteFields {
  @override
  late final TextEditingController title;
  @override
  late final TextEditingController site;
  @override
  late final TextEditingController notes;

  @override
  EditNotaState build() {
    title = TextEditingController();
    site = TextEditingController();
    notes = TextEditingController();

    ref.onDispose(() {
      title.dispose();
      site.dispose();
      notes.dispose();
    });

    return EditNotaState(
      startTime: DateTime.now(),
      endTime: DateTime.now(),
      isImportant: false,
      notificationMode: 'notificacion',
      alarmaCreada: false,
      alarmTime: DateTime.now(),
      alarmaHora: '',
      alarmaActivadaString: 'Sin recordatorio',
      loading: true,
    );
  }

  Future<void> load(int id) async {
    final note = await NotasDB.instance.select(id);

    title.text = note.title ?? '';
    site.text = note.site ?? '';
    notes.text = note.notes ?? '';

    final start = DateTime.fromMillisecondsSinceEpoch(
      note.startTimeMilliseconds!,
    );
    final end = DateTime.fromMillisecondsSinceEpoch(note.endTimeMilliseconds!);

    final alarmaCreada = note.isAlarmaCreated ?? false;
    final etiquetaAlarma = note.alarmaActivadaString ?? 'Sin recordatorio';

    // Preferir siempre la fecha completa si la base de datos la conserva.
    DateTime horaAlarma = start;
    if (alarmaCreada) {
      if (note.alarmaTimestamp != null) {
        horaAlarma = DateTime.fromMillisecondsSinceEpoch(note.alarmaTimestamp!);
      } else {
        // Recuperar las opciones estándar usando la fecha del evento.
        switch (etiquetaAlarma) {
          case 'Al Principio':
            horaAlarma = start;
            break;
          case '5 minutos de anticipación':
            horaAlarma = start.subtract(const Duration(minutes: 5));
            break;
          case '30 minutos de anticipación':
            horaAlarma = start.subtract(const Duration(minutes: 30));
            break;
          case '1 hora de anticipación':
            horaAlarma = start.subtract(const Duration(hours: 1));
            break;
          case '1 día de antelación':
            horaAlarma = start.subtract(const Duration(days: 1));
            break;
          default:
            // Para recordatorios personalizados, recuperar HH:mm.
            final partes = (note.alarmaHora ?? '').split(':');
            if (partes.length == 2) {
              final hora = int.tryParse(partes[0]);
              final minuto = int.tryParse(partes[1]);
              if (hora != null &&
                  minuto != null &&
                  hora >= 0 &&
                  hora <= 23 &&
                  minuto >= 0 &&
                  minuto <= 59) {
                horaAlarma = DateTime(
                  start.year,
                  start.month,
                  start.day,
                  hora,
                  minuto,
                );
                // Si la hora supera la hora del evento, el aviso
                // corresponde al día anterior.
                if (horaAlarma.isAfter(start)) {
                  horaAlarma = horaAlarma.subtract(const Duration(days: 1));
                }
              }
            }
            break;
        }
      }
    }

    state = state.copyWith(
      currentNote: note,
      startTime: start,
      endTime: end,
      isImportant: note.isImportant ?? false,
      notificationMode: note.notificationMode,
      alarmaCreada: alarmaCreada,
      recurrence: note.recurrence,
      categorias: note.categorias,
      latitude: note.latitude,
      longitude: note.longitude,
      alarmTime: horaAlarma,
      alarmaHora: note.alarmaHora ?? '',
      alarmaActivadaString: etiquetaAlarma,
      loading: false,
    );
  }

  @override
  void setStartTime(DateTime value) {
    final alarmaActual = state.alarmTime;
    final alarmaActualizada = DateTime(
      value.year,
      value.month,
      value.day,
      alarmaActual.hour,
      alarmaActual.minute,
    );

    state = state.copyWith(
      startTime: value,
      endTime: state.endTime.isBefore(value) ? value : null,
      alarmTime: alarmaActualizada,
      alarmaHora: alarmaActualizada.formatDateTime24H.toString(),
    );
  }

  @override
  void setEndTime(DateTime value) {
    state = state.copyWith(endTime: value);
  }

  @override
  void toggleImportant() {
    state = state.copyWith(isImportant: !state.isImportant);
  }

  void setImportant(bool value) {
    state = state.copyWith(isImportant: value);
  }

  @override
  void setNotificationMode(String value) {
    state = state.copyWith(
      notificationMode: value == 'alarma' ? 'alarma' : 'notificacion',
    );
  }

  @override
  void setAlarmaCreada(bool value) {
    state = state.copyWith(alarmaCreada: value);
  }

  /// Aplica una ubicación elegida en el selector (texto + coordenadas).
  @override
  void applyUbicacion(SavedLocation location) {
    site.text = location.displayText;
    state = state.copyWith(
      latitude: location.latitude,
      longitude: location.longitude,
    );
  }

  @override
  void setCategorias(List<String> categorias) {
    state = state.copyWith(categorias: List.unmodifiable(categorias));
  }

  void toggleCategoria(String nombre) {
    final actuales = List<String>.from(state.categorias);
    if (actuales.contains(nombre)) {
      actuales.remove(nombre);
    } else {
      actuales.add(nombre);
    }
    setCategorias(actuales);
  }

  /// Al escribir manualmente se pierden las coordenadas anteriores.
  @override
  void limpiarCoordenadas() {
    if (state.latitude == null && state.longitude == null) return;
    state = state.copyWith(latitude: null, longitude: null);
  }

  @override
  void setRecurrence(String value) {
    state = state.copyWith(
      recurrence:
          const {'', 'daily', 'weekly', 'monthly', 'yearly'}.contains(value)
          ? value
          : '',
    );
  }

  @override
  void setAlarmaTime(DateTime value) {
    state = state.copyWith(
      alarmTime: value,
      alarmaHora: value.formatDateTime24H.toString(),
    );
  }

  @override
  void setAlarmaActivadaString(String value) {
    state = state.copyWith(alarmaActivadaString: value);
  }

  void setAlarmaHoraString(String value) {
    state = state.copyWith(alarmaHora: value);
  }

  Future<List<NoteChange>> editNote(Task oldNote) async {
    if (oldNote.id == null) {
      throw StateError('La nota no tiene un ID válido.');
    }

    // Capturar todos los datos antes del primer await.
    final notaId = oldNote.id!;
    final alarmaId = oldNote.idAlarma ?? notaId;
    final titulo = title.text;
    final textoNotas = notes.text;
    final importante = state.isImportant;
    final notificationMode = state.notificationMode;
    final inicio = state.startTime;
    final fin = state.endTime;
    final alarmaCreada = state.alarmaCreada;
    final horaAlarma = state.alarmTime;
    final alarmaHora = state.alarmaHora;
    final alarmaActivada = state.alarmaActivadaString;
    final recurrence = state.recurrence;

    final changes = await NotasDB.instance.editBatch(
      [oldNote],
      replacement: Task(
        id: notaId,
        syncKey: oldNote.syncKey,
        syncRevision: oldNote.syncRevision,
        isCompleted: oldNote.isCompleted,
        systemCalendarId: oldNote.systemCalendarId,
        systemCalendarEventId: oldNote.systemCalendarEventId,
        systemCalendarOccurrenceStartMs:
            oldNote.systemCalendarOccurrenceStartMs,
        systemCalendarTitle: oldNote.systemCalendarTitle,
        systemCalendarLocation: oldNote.systemCalendarLocation,
        systemCalendarDescription: oldNote.systemCalendarDescription,
        systemCalendarSourceStartMs: oldNote.systemCalendarSourceStartMs,
        systemCalendarSourceEndMs: oldNote.systemCalendarSourceEndMs,
        title: titulo,
        site: site.text,
        notes: textoNotas,
        isImportant: importante,
        notificationMode: notificationMode,
        startTimeMilliseconds: inicio.millisecondsSinceEpoch,
        endTimeMilliseconds: fin.millisecondsSinceEpoch,
        idAlarma: alarmaId,
        alarmaHora: alarmaHora,
        alarmaTimestamp: alarmaCreada
            ? horaAlarma.millisecondsSinceEpoch
            : null,
        alarmaActivadaString: alarmaActivada,
        isAlarmaCreated: alarmaCreada,
        recurrence: recurrence,
        categorias: state.categorias,
        latitude: state.latitude,
        longitude: state.longitude,
      ),
    );

    // La nota ya está guardada. Un fallo de notificaciones no debe
    // impedir que se actualicen las listas ni confundirse con un fallo
    // al guardar los datos de la nota.
    try {
      if (alarmaCreada) {
        await NotificacionesService.instance.programarNota(
          interactivo: true,
          recurrence: recurrence,
          id: alarmaId,
          titulo: 'Nota: $titulo',
          mensaje: textoNotas,
          fechaRecordatorio: horaAlarma,
          modoAviso: notificationMode,
        );
      } else {
        await NotificacionesService.instance.cancelar(alarmaId);
      }
    } catch (error, stackTrace) {
      debugPrint(
        'La nota $notaId se guardó, pero falló la sincronización '
        'de su recordatorio: $error',
      );
      debugPrintStack(stackTrace: stackTrace);
    }

    // No usar ref si este notifier ya se ha destruido.
    if (!ref.mounted) return changes;

    await ref.read(notasListProvider.notifier).reload();
    if (!ref.mounted) return changes;

    await ref.read(notasProvider.notifier).reload();
    return changes;
  }
}

final editNotaProvider =
    NotifierProvider.autoDispose<EditNotaNotifier, EditNotaState>(
      EditNotaNotifier.new,
    );
