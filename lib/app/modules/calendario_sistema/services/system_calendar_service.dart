import 'package:calendario2/app/data/local/taskDatabase.dart';
import 'package:calendario2/app/data/model/taskModel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SystemCalendarEvent {
  final String id;
  final String title;
  final String? description;
  final String? location;
  final int startMs;
  final int endMs;
  final int calendarId;

  const SystemCalendarEvent({
    required this.id,
    required this.title,
    this.description,
    this.location,
    required this.startMs,
    required this.endMs,
    required this.calendarId,
  });

  factory SystemCalendarEvent.fromMap(Map<dynamic, dynamic> map) {
    return SystemCalendarEvent(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Sin título',
      description: map['description']?.toString(),
      location: map['location']?.toString(),
      startMs: (map['startMs'] as num?)?.toInt() ?? 0,
      endMs: (map['endMs'] as num?)?.toInt() ?? 0,
      calendarId: (map['calendarId'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Calendario del sistema (Google, Outlook, local...) visible en el teléfono.
class SystemCalendarInfo {
  final int id;
  final String name;
  final String? accountType;

  /// Color ARGB del calendario según el sistema (puede venir a 0).
  final int? color;

  const SystemCalendarInfo({
    required this.id,
    required this.name,
    this.accountType,
    this.color,
  });

  factory SystemCalendarInfo.fromMap(Map<dynamic, dynamic> map) {
    return SystemCalendarInfo(
      id: (map['id'] as num?)?.toInt() ?? 0,
      name: map['name']?.toString() ?? 'Calendario',
      accountType: map['accountType']?.toString(),
      color: (map['color'] as num?)?.toInt(),
    );
  }
}

/// Puente con el calendario del sistema (Android CalendarContract).
/// En el teléfono, la cuenta de Google y las demás apps ya publican sus
/// eventos en ese calendario: leerlo/escribirlo evita el OAuth directo
/// con Google (que exigiría verificación CASA). Fuera de Android no está
/// soportado (en iOS haría falta EventKit).
abstract class SystemCalendarService {
  static const _channel = MethodChannel('calendario/system_calendar');

  static bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> hasPermission() async {
    final result = await _channel.invokeMethod<bool>('hasPermission');
    return result ?? false;
  }

  /// Pide READ_CALENDAR + WRITE_CALENDAR y devuelve si se concedieron.
  static Future<bool> requestPermission() async {
    final result = await _channel.invokeMethod<bool>('requestPermission');
    return result ?? false;
  }

  static Future<List<SystemCalendarEvent>> listEvents(
    int fromMs,
    int toMs,
  ) async {
    final raw = await _channel.invokeListMethod<dynamic>('listEvents', {
      'fromMs': fromMs,
      'toMs': toMs,
    });
    return [
      for (final item in raw ?? const [])
        if (item is Map) SystemCalendarEvent.fromMap(item),
    ];
  }

  /// Periodos ofrecidos al importar. "Todo" cubre 5 años (los eventos
  /// recurrentes del sistema se expanden por rango en el móvil).
  static const importPeriods = <({int days, String label})>[
    (days: 7, label: 'Próximos 7 días'),
    (days: 30, label: 'Próximos 30 días'),
    (days: 90, label: 'Próximos 90 días'),
    (days: 180, label: 'Próximos 6 meses'),
    (days: 365, label: 'Próximo año'),
    (days: 1825, label: 'Todo el calendario (5 años)'),
  ];

  /// Calendarios que suelen ser de días festivos y no se quiere importar
  /// como notas (se ofrecen desmarcados en el diálogo de importación).
  static bool isHolidayCalendarName(String name) {
    final normalized = name.toLowerCase();
    return normalized.contains('festiv') ||
        normalized.contains('fiesta') ||
        normalized.contains('holiday') ||
        normalized.contains('feriado') ||
        normalized.contains('vacaciones');
  }

  static Future<List<SystemCalendarInfo>> listCalendars() async {
    final raw = await _channel.invokeListMethod<dynamic>('listCalendars');
    return [
      for (final item in raw ?? const [])
        if (item is Map) SystemCalendarInfo.fromMap(item),
    ];
  }

  static String normalizeTitle(String title) =>
      title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Clave de deduplicación al importar: título normalizado + día.
  static String importKey(String title, int startMs) {
    final date = DateTime.fromMillisecondsSinceEpoch(startMs);
    final day =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    return '${normalizeTitle(title)}|$day';
  }

  /// Clave de deduplicación al exportar: título normalizado + instante exacto.
  static String exportKey(String title, int startMs) =>
      '${normalizeTitle(title)}|$startMs';

  /// Crea un evento en el primer calendario escribible del sistema.
  /// Devuelve el id del evento, o null si no se pudo crear.
  static Future<String?> createEvent({
    required String title,
    String? description,
    String? location,
    required int startMs,
    required int endMs,
  }) async {
    final result = await _channel.invokeMethod<dynamic>('createEvent', {
      'title': title,
      'description': description,
      'location': location,
      'startMs': startMs,
      'endMs': endMs,
    });
    return result?.toString();
  }

  /// Edita un evento ya creado en el sistema (por id). Devuelve si se guardó.
  static Future<bool> updateEvent({
    required String id,
    required String title,
    String? description,
    String? location,
    required int startMs,
    required int endMs,
  }) async {
    final result = await _channel.invokeMethod<bool>('updateEvent', {
      'id': id,
      'title': title,
      'description': description,
      'location': location,
      'startMs': startMs,
      'endMs': endMs,
    });
    return result ?? false;
  }

  /// Busca la nota ya importada que corresponde a [event].
  ///
  /// Identidad principal: id del evento del sistema + calendario +
  /// inicio (las ocurrencias de un evento recurrente comparten id pero
  /// distinta hora de inicio). Si solo hay una nota con ese id y cambió
  /// su hora, se considera el mismo evento movido. Compatibilidad: las
  /// notas importadas antes de guardar la referencia (sin id) se
  /// emparejan por título normalizado + día, una sola vez.
  static Task? findImportMatch(List<Task> existing, SystemCalendarEvent event) {
    final sameEvent = existing
        .where(
          (note) =>
              note.systemEventId == event.id &&
              note.systemCalendarId == event.calendarId,
        )
        .toList();
    if (sameEvent.isNotEmpty) {
      for (final note in sameEvent) {
        if (note.startTimeMilliseconds == event.startMs) return note;
      }
      return sameEvent.length == 1 ? sameEvent.single : null;
    }
    final legacyKey = importKey(event.title, event.startMs);
    for (final note in existing) {
      if (note.systemEventId != null) continue;
      if (note.startTimeMilliseconds != null &&
          importKey(note.title ?? '', note.startTimeMilliseconds!) ==
              legacyKey) {
        return note;
      }
    }
    return null;
  }

  /// Importa los eventos del rango como notas. La deduplicación usa la
  /// referencia al evento de origen (id + calendario + inicio); las
  /// notas ya importadas se actualizan si el evento cambió, conservando
  /// categorías manuales, estado completado, recurrencia, coordenadas
  /// y alarmas. Los eventos que desaparecen del sistema NO borran la
  /// nota (ya es del usuario). Si [calendarIds] no es null, solo de
  /// esos calendarios.
  static Future<({int imported, int updated, int skipped, int total})>
  importEvents({
    required int fromMs,
    required int toMs,
    Set<int>? calendarIds,
  }) async {
    final all = await listEvents(fromMs, toMs);
    final events = calendarIds == null
        ? all
        : all.where((event) => calendarIds.contains(event.calendarId)).toList();
    // El calendario del sistema no ofrece categorías de usuario (solo
    // nombre/color del calendario, que NO se convierten en categorías):
    // toda nota importada nueva recibe la categoría Importación.
    final categoriaImportacion = await NotasDB.instance
        .asegurarCategoriaImportacion();
    final existing = await NotasDB.instance.getNotesFromDB();
    var imported = 0;
    var updated = 0;
    var skipped = 0;
    for (final event in events) {
      final endMs = event.endMs > event.startMs
          ? event.endMs
          : event.startMs + 3600000;
      final site = (event.location != null && event.location!.trim().isNotEmpty)
          ? event.location!.trim()
          : 'Calendario del sistema';
      final match = findImportMatch(existing, event);
      if (match != null) {
        final changed =
            match.systemEventId != event.id ||
            match.systemCalendarId != event.calendarId ||
            match.title != event.title ||
            match.notes != event.description ||
            match.site != site ||
            match.startTimeMilliseconds != event.startMs ||
            match.endTimeMilliseconds != endMs;
        final necesitaImportacion =
            match.categorias.isEmpty && match.systemEventId == null;
        if (!changed && !necesitaImportacion) {
          skipped++;
          continue;
        }
        final actualizada = Task(
          id: match.id,
          title: event.title,
          site: site,
          notes: event.description,
          startTimeMilliseconds: event.startMs,
          endTimeMilliseconds: endMs,
          isImportant: match.isImportant,
          idAlarma: match.idAlarma,
          alarmaHora: match.alarmaHora,
          alarmaTimestamp: match.alarmaTimestamp,
          alarmaActivadaString: match.alarmaActivadaString,
          isAlarmaCreated: match.isAlarmaCreated,
          notificationMode: match.notificationMode,
          syncKey: match.syncKey,
          syncRevision: match.syncRevision,
          isCompleted: match.isCompleted,
          recurrence: match.recurrence,
          latitude: match.latitude,
          longitude: match.longitude,
          categorias: match.categorias.isNotEmpty
              ? match.categorias
              : [categoriaImportacion],
          systemEventId: event.id,
          systemCalendarId: event.calendarId,
        );
        await NotasDB.instance.update(actualizada);
        final index = existing.indexOf(match);
        if (index >= 0) existing[index] = actualizada;
        updated++;
        continue;
      }
      final nueva = Task(
        title: event.title,
        notes: event.description,
        site: site,
        categorias: [categoriaImportacion],
        startTimeMilliseconds: event.startMs,
        endTimeMilliseconds: endMs,
        systemEventId: event.id,
        systemCalendarId: event.calendarId,
      );
      await NotasDB.instance.insertNotas(nueva);
      existing.add(nueva);
      imported++;
    }
    return (
      imported: imported,
      updated: updated,
      skipped: skipped,
      total: events.length,
    );
  }

  static const _autoImportKey = 'calendario_sistema_auto_import';
  static const _autoImportLastKey = 'calendario_sistema_auto_last_ms';
  static bool _autoImportRunning = false;

  static Future<bool> isAutoImportEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoImportKey) ?? false;
  }

  static Future<void> setAutoImportEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoImportKey, enabled);
  }

  /// Si la auto-importación está activada, trae los eventos nuevos
  /// (desde la última revisión, con un día de solape, hasta +90 días).
  /// Devuelve cuántas notas nuevas importó; nunca lanza.
  static Future<int> tryAutoImport() async {
    if (!isSupportedPlatform || _autoImportRunning) return 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_autoImportKey) != true) return 0;
      if (!await hasPermission()) return 0;
      _autoImportRunning = true;
      final now = DateTime.now();
      final last = prefs.getInt(_autoImportLastKey) ?? 0;
      final from = last > 0
          ? last - const Duration(days: 1).inMilliseconds
          : DateTime(
              now.year,
              now.month,
              now.day,
            ).subtract(const Duration(days: 1)).millisecondsSinceEpoch;
      final to = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 90)).millisecondsSinceEpoch;
      final result = await importEvents(fromMs: from, toMs: to);
      await prefs.setInt(_autoImportLastKey, now.millisecondsSinceEpoch);
      return result.imported;
    } catch (error) {
      debugPrint('[CALENDARIO SISTEMA] Auto-importación omitida: $error');
      return 0;
    } finally {
      _autoImportRunning = false;
    }
  }
}
