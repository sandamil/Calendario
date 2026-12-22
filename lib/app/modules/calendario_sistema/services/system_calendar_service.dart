import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SystemCalendarEvent {
  final String id;
  final String title;
  final String? description;
  final int startMs;
  final int endMs;
  final int calendarId;

  const SystemCalendarEvent({
    required this.id,
    required this.title,
    this.description,
    required this.startMs,
    required this.endMs,
    required this.calendarId,
  });

  factory SystemCalendarEvent.fromMap(Map<dynamic, dynamic> map) {
    return SystemCalendarEvent(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Sin título',
      description: map['description']?.toString(),
      startMs: (map['startMs'] as num?)?.toInt() ?? 0,
      endMs: (map['endMs'] as num?)?.toInt() ?? 0,
      calendarId: (map['calendarId'] as num?)?.toInt() ?? 0,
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
    required int startMs,
    required int endMs,
  }) async {
    final result = await _channel.invokeMethod<dynamic>('createEvent', {
      'title': title,
      'description': description,
      'startMs': startMs,
      'endMs': endMs,
    });
    return result?.toString();
  }
}
