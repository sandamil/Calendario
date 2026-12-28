import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';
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
  final bool writable;
  final String? account;
  final int id;
  final String name;
  final String? accountType;

  /// Color ARGB del calendario según el sistema (puede venir a 0).
  final int? color;

  const SystemCalendarInfo({
    this.writable = false,
    this.account,
    required this.id,
    required this.name,
    this.accountType,
    this.color,
  });

  factory SystemCalendarInfo.fromMap(Map<dynamic, dynamic> map) {
    return SystemCalendarInfo(
      writable: map["writable"] == true,
      account: map["account"]?.toString(),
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
  static String occurrenceKey(int calendarId, String eventId, int startMs) =>
      '$calendarId|$eventId|$startMs';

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
  static Future<bool> requestWrite() async =>
      await _channel.invokeMethod<bool>('requestWrite') ?? false;
  static Future<String?> createEvent({
    required int calendarId,
    required String title,
    String? description,
    String? location,
    required int startMs,
    required int endMs,
  }) async {
    final result = await _channel.invokeMethod<dynamic>('createEvent', {
      'calendarId': calendarId,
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

  /// Importa los eventos del rango como notas, evitando duplicados por
  /// título + día. Si [calendarIds] no es null, solo de esos calendarios.
  static Future<({int imported, int updated, int skipped, int total})>
  importEvents({
    required int fromMs,
    required int toMs,
    Set<int>? calendarIds,
  }) async {
    final all = await listEvents(fromMs, toMs);
    final events = calendarIds == null
        ? all
        : all.where((e) => calendarIds.contains(e.calendarId)).toList();
    return importEventsForTesting(events: events, database: NotasDB.instance);
  }

  @visibleForTesting
  static Future<({int imported, int updated, int skipped, int total})>
  importEventsForTesting({
    required List<SystemCalendarEvent> events,
    required NotasDB database,
  }) async {
    final category = await database.asegurarCategoriaImportacion();
    final existing = await database.getNotesFromDB();
    final used = <int>{};
    var imported = 0, updated = 0, skipped = 0;
    for (final event in events) {
      if (event.id.isEmpty) {
        skipped++;
        continue;
      }
      final exact = existing
          .where(
            (n) =>
                n.systemCalendarId == event.calendarId &&
                n.systemCalendarEventId == event.id &&
                n.systemCalendarOccurrenceStartMs == event.startMs,
          )
          .toList();
      Task? note;
      var adoptedLegacy = false;
      if (exact.length == 1) {
        note = exact.single;
      } else if (exact.length > 1) {
        skipped++;
        continue;
      } else {
        final sameId = existing
            .where(
              (n) =>
                  n.systemCalendarId == event.calendarId &&
                  n.systemCalendarEventId == event.id &&
                  !used.contains(n.id),
            )
            .toList();
        if (sameId.length == 1) {
          note = sameId.single;
        } else if (sameId.length > 1) {
          skipped++;
          continue;
        } else {
          final legacy = existing
              .where(
                (n) =>
                    n.systemCalendarId == null &&
                    n.systemCalendarEventId == null &&
                    n.startTimeMilliseconds != null &&
                    importKey(n.title ?? '', n.startTimeMilliseconds!) ==
                        importKey(event.title, event.startMs) &&
                    !used.contains(n.id),
              )
              .toList();
          if (legacy.length == 1) {
            note = legacy.single;
            adoptedLegacy = true;
          } else if (legacy.length > 1) {
            skipped++;
            continue;
          }
        }
      }
      final location = event.location?.trim().isNotEmpty == true
          ? event.location!.trim()
          : 'Calendario del sistema';
      final end = event.endMs > event.startMs
          ? event.endMs
          : event.startMs + 3600000;
      if (note == null) {
        note = Task(
          title: event.title,
          notes: event.description,
          site: location,
          categorias: [category],
          startTimeMilliseconds: event.startMs,
          endTimeMilliseconds: end,
        );
        imported++;
      } else {
        if (note.id != null) used.add(note.id!);
        // Solo se sobrescribe un campo si el usuario no lo tocó desde la
        // importación (sigue igual que la foto del origen).
        final newTitle =
            (!adoptedLegacy &&
                (note.systemCalendarTitle == null ||
                    note.title == note.systemCalendarTitle))
            ? event.title
            : note.title;
        final newNotes =
            (!adoptedLegacy &&
                (note.systemCalendarDescription == null ||
                    note.notes == note.systemCalendarDescription))
            ? event.description
            : note.notes;
        final newSite =
            (!adoptedLegacy &&
                (note.systemCalendarLocation == null ||
                    note.site == note.systemCalendarLocation))
            ? location
            : note.site;
        final newStart =
            (!adoptedLegacy &&
                (note.systemCalendarSourceStartMs == null ||
                    note.startTimeMilliseconds ==
                        note.systemCalendarSourceStartMs))
            ? event.startMs
            : note.startTimeMilliseconds;
        final newEnd =
            (!adoptedLegacy &&
                (note.systemCalendarSourceEndMs == null ||
                    note.endTimeMilliseconds == note.systemCalendarSourceEndMs))
            ? end
            : note.endTimeMilliseconds;
        final changed =
            adoptedLegacy ||
            newTitle != note.title ||
            newNotes != note.notes ||
            newSite != note.site ||
            newStart != note.startTimeMilliseconds ||
            newEnd != note.endTimeMilliseconds ||
            note.systemCalendarId != event.calendarId ||
            note.systemCalendarEventId != event.id ||
            note.systemCalendarOccurrenceStartMs != event.startMs ||
            note.systemCalendarTitle != event.title ||
            note.systemCalendarDescription != event.description ||
            note.systemCalendarLocation != location ||
            note.systemCalendarSourceStartMs != event.startMs ||
            note.systemCalendarSourceEndMs != end;
        if (!changed) {
          skipped++;
          continue;
        }
        note.title = newTitle;
        note.notes = newNotes;
        note.site = newSite;
        note.startTimeMilliseconds = newStart;
        note.endTimeMilliseconds = newEnd;
        updated++;
      }
      note.systemCalendarId = event.calendarId;
      note.systemCalendarEventId = event.id;
      note.systemCalendarOccurrenceStartMs = event.startMs;
      note.systemCalendarTitle = event.title;
      note.systemCalendarDescription = event.description;
      note.systemCalendarLocation = location;
      note.systemCalendarSourceStartMs = event.startMs;
      note.systemCalendarSourceEndMs = end;
      if (note.id == null) {
        note.id = await database.insertNotas(note);
        if (note.id != null) used.add(note.id!);
        existing.add(note);
      } else {
        await database.update(note);
      }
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
