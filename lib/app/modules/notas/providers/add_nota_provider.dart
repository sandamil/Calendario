import 'note_editor.dart';

import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/config/util/constant.dart';
import 'package:calendario2/config/util/date_utils.dart';
import 'package:calendario2/app/modules/notas/services/notificaciones_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:calendario2/app/modules/notas/services/location_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const Object _noCoordinateChange = Object();

class AddNotaState implements NoteDraft {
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
  final bool firstTime;
  final int idGenerated;

  const AddNotaState({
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
    required this.firstTime,
    required this.idGenerated,
  });

  AddNotaState copyWith({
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
    bool? firstTime,
    int? idGenerated,
  }) {
    return AddNotaState(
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
      firstTime: firstTime ?? this.firstTime,
      idGenerated: idGenerated ?? this.idGenerated,
    );
  }
}

class AddNotaNotifier extends Notifier<AddNotaState> implements NoteFields {
  @override
  late final TextEditingController title;
  @override
  late final TextEditingController site;
  @override
  late final TextEditingController notes;

  @override
  AddNotaState build() {
    title = TextEditingController();
    site = TextEditingController();
    notes = TextEditingController();

    ref.onDispose(() {
      title.dispose();
      site.dispose();
      notes.dispose();
    });

    final now = DateTime.now();
    return AddNotaState(
      startTime: now,
      endTime: now,
      isImportant: false,
      notificationMode: 'notificacion',
      alarmaCreada: false,
      alarmTime: now,
      alarmaHora: '',
      alarmaActivadaString: 'Sin recordatorio',
      firstTime: false,
      idGenerated: int.parse(randomIdGenerator()),
    );
  }

  void setInitialDate(DateTime date) {
    final civil = DateTime(
      date.year,
      date.month,
      date.day,
      date.hour,
      date.minute,
      date.second,
      date.millisecond,
      date.microsecond,
    );
    state = state.copyWith(startTime: civil, endTime: civil, alarmTime: civil);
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

  void setEndDate(DateTime value) {
    final current = state.endTime;
    var updated = DateTime(
      value.year,
      value.month,
      value.day,
      current.hour,
      current.minute,
    );
    if (updated.isBefore(state.startTime)) updated = state.startTime;
    state = state.copyWith(endTime: updated);
  }

  void setEndClock(TimeOfDay value) {
    final current = state.endTime;
    var updated = DateTime(
      current.year,
      current.month,
      current.day,
      value.hour,
      value.minute,
    );
    if (updated.isBefore(state.startTime)) updated = state.startTime;
    state = state.copyWith(endTime: updated);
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

  void setFirstTime(bool value) {
    state = state.copyWith(firstTime: value);
  }

  void resetForm() {
    title.clear();
    site.clear();
    notes.clear();

    final now = DateTime.now();
    state = AddNotaState(
      startTime: now,
      endTime: now,
      isImportant: false,
      notificationMode: 'notificacion',
      alarmaCreada: false,
      alarmTime: now,
      alarmaHora: '',
      alarmaActivadaString: 'Sin recordatorio',
      firstTime: false,
      idGenerated: int.parse(randomIdGenerator()),
    );
  }

  bool _saving = false;

  Future<bool> saveNota({int? id}) async {
    if (_saving) return false;
    _saving = true;

    try {
      final currentState = state;
      final notaId = id ?? currentState.idGenerated;
      final titleText = title.text;
      final siteText = site.text;
      final notesText = notes.text;

      final nota = Task(
        id: notaId,
        title: titleText,
        site: siteText,
        notes: notesText,
        isImportant: currentState.isImportant,
        notificationMode: currentState.notificationMode,
        startTimeMilliseconds: currentState.startTime.millisecondsSinceEpoch,
        endTimeMilliseconds: currentState.endTime.millisecondsSinceEpoch,
        idAlarma: notaId,
        alarmaHora: currentState.alarmaHora,
        alarmaTimestamp: currentState.alarmaCreada
            ? currentState.alarmTime.millisecondsSinceEpoch
            : null,
        alarmaActivadaString: currentState.alarmaActivadaString,
        isAlarmaCreated: currentState.alarmaCreada,
        recurrence: currentState.recurrence,
        categorias: currentState.categorias,
        latitude: currentState.latitude,
        longitude: currentState.longitude,
      );

      var insertedId = await NotasDB.instance.insertNotas(nota);
      var attempts = 0;

      while (insertedId <= 0 && attempts < 5) {
        final newId = int.parse(randomIdGenerator());
        nota.id = newId;
        nota.idAlarma = newId;
        state = state.copyWith(idGenerated: newId);
        insertedId = await NotasDB.instance.insertNotas(nota);
        attempts++;
      }

      if (insertedId <= 0) return false;

      try {
        if (currentState.alarmaCreada) {
          await NotificacionesService.instance.programarNota(
            interactivo: true,
            recurrence: currentState.recurrence,
            id: nota.id!,
            titulo: 'Nota: $titleText',
            mensaje: notesText,
            fechaRecordatorio: currentState.alarmTime,
            modoAviso: currentState.notificationMode,
          );
        } else {
          await NotificacionesService.instance.cancelar(nota.id!);
        }
      } catch (error, stackTrace) {
        debugPrint('Nota guardada; error al sincronizar recordatorio: $error');
        debugPrintStack(stackTrace: stackTrace);
      }

      try {
        await ref.read(notasListProvider.notifier).reload();
        await ref.read(notasProvider.notifier).reload();
      } catch (error, stackTrace) {
        debugPrint('Nota guardada; error al actualizar las listas: $error');
        debugPrintStack(stackTrace: stackTrace);
      }

      resetForm();
      return true;
    } finally {
      _saving = false;
    }
  }
}

final addNotaProvider = NotifierProvider<AddNotaNotifier, AddNotaState>(
  AddNotaNotifier.new,
);
