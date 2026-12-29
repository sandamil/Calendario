import 'dart:convert';

/// Categoría de nota definida por el usuario (nombre único + color ARGB).
class CategoriaNota {
  final int? id;
  final String nombre;
  final int color;

  const CategoriaNota({this.id, required this.nombre, required this.color});

  static const defaultColor = 0xFF607D8B;

  CategoriaNota copyWith({String? nombre, int? color}) => CategoriaNota(
    id: id,
    nombre: nombre ?? this.nombre,
    color: color ?? this.color,
  );
}

List<String> decodeCategorias(dynamic value) {
  if (value == null) return const [];
  if (value is List) {
    return [
      for (final item in value)
        if (item.toString().trim().isNotEmpty) item.toString().trim(),
    ];
  }
  final text = value.toString().trim();
  if (text.isEmpty) return const [];
  if (text.startsWith('[')) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is List) {
        return [
          for (final item in decoded)
            if (item.toString().trim().isNotEmpty) item.toString().trim(),
        ];
      }
    } catch (_) {
      return const [];
    }
    return const [];
  }
  return [
    for (final part in text.split(','))
      if (part.trim().isNotEmpty) part.trim(),
  ];
}

class Task {
  // Solo en memoria, para verificar la serie al actuar desde una ocurrencia.
  Map<String, Object?>? seriesSnapshot;
  Map<int, ({String title, String body})>? overrides;
  int? id;
  String? title;
  String? site;
  String? notes;
  int? startTimeMilliseconds;
  int? endTimeMilliseconds;
  // String? time;
  bool? isImportant;
  int? idAlarma;
  String? alarmaHora;
  int? alarmaTimestamp;
  String? alarmaActivadaString;
  bool? isAlarmaCreated;
  String notificationMode;
  String? syncKey;
  int? syncRevision;
  bool isCompleted;

  /// '' (sin repetir) | daily | weekly | monthly | yearly
  String recurrence;

  /// Coordenadas de la ubicación (site) cuando se eligieron en el mapa o
  /// en una búsqueda; null si la ubicación es solo texto. Solo locales:
  /// al sincronizar viaja el texto de [site].
  double? latitude;
  double? longitude;

  /// Nombres de categorías asignadas a la nota (varias posibles).
  /// Campo local: no viaja en la sincronización compartida.
  List<String> categorias;
  int? systemCalendarId;
  String? systemCalendarEventId;
  int? systemCalendarOccurrenceStartMs;
  String? systemCalendarTitle;
  String? systemCalendarDescription;
  String? systemCalendarLocation;
  int? systemCalendarSourceStartMs;
  int? systemCalendarSourceEndMs;

  Task({
    this.id,
    this.title,
    this.site,
    this.notes,
    this.startTimeMilliseconds,
    this.endTimeMilliseconds,
    // this.time,
    this.isImportant,
    this.idAlarma,
    this.alarmaHora,
    this.alarmaTimestamp,
    this.alarmaActivadaString,
    this.isAlarmaCreated,
    this.notificationMode = 'notificacion',
    this.syncKey,
    this.syncRevision,
    this.isCompleted = false,
    this.recurrence = '',
    this.latitude,
    this.longitude,
    this.categorias = const [],
    this.systemCalendarId,
    this.systemCalendarEventId,
    this.systemCalendarOccurrenceStartMs,
    this.systemCalendarTitle,
    this.systemCalendarDescription,
    this.systemCalendarLocation,
    this.systemCalendarSourceStartMs,
    this.systemCalendarSourceEndMs,
  });

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'title': title,
      'site': site,
      'notes': notes,
      'startTimeMilliseconds': startTimeMilliseconds,
      'endTimeMilliseconds': endTimeMilliseconds,
      // 'time': time,
      'isImportant': isImportant == true ? 1 : 0,
      'idAlarma': idAlarma,
      'alarmaHora': alarmaHora,
      'alarmaTimestamp': alarmaTimestamp,
      'alarmaActivadaString': alarmaActivadaString,
      'isAlarmaCreated': isAlarmaCreated == true ? 1 : 0,
      'notificationMode': notificationMode,
      'syncKey': syncKey,
      'syncRevision': syncRevision ?? 0,
      'isCompleted': isCompleted ? 1 : 0,
      'recurrence': recurrence,
      'latitude': latitude,
      'longitude': longitude,
      'categorias': jsonEncode(categorias),
      'systemCalendarId': systemCalendarId,
      'systemCalendarEventId': systemCalendarEventId,
      'systemCalendarOccurrenceStartMs': systemCalendarOccurrenceStartMs,
      'systemCalendarTitle': systemCalendarTitle,
      'systemCalendarDescription': systemCalendarDescription,
      'systemCalendarLocation': systemCalendarLocation,
      'systemCalendarSourceStartMs': systemCalendarSourceStartMs,
      'systemCalendarSourceEndMs': systemCalendarSourceEndMs,
    };
  }

  Task.fromMap(Map<dynamic, dynamic> map)
    : notificationMode = map['notificationMode']?.toString() == 'alarma'
          ? 'alarma'
          : 'notificacion',
      syncKey = map['syncKey']?.toString(),
      syncRevision = (map['syncRevision'] as num?)?.toInt(),
      isCompleted =
          map['isCompleted'] == 1 ||
          map['isCompleted'] == true ||
          map['isCompleted'].toString() == '1',
      recurrence = map['recurrence']?.toString() ?? '',
      latitude = (map['latitude'] as num?)?.toDouble(),
      longitude = (map['longitude'] as num?)?.toDouble(),
      categorias = decodeCategorias(map['categorias']),
      systemCalendarId = (map['systemCalendarId'] as num?)?.toInt(),
      systemCalendarEventId = map['systemCalendarEventId']?.toString(),
      systemCalendarOccurrenceStartMs =
          (map['systemCalendarOccurrenceStartMs'] as num?)?.toInt(),
      systemCalendarTitle = map['systemCalendarTitle']?.toString(),
      systemCalendarDescription = map['systemCalendarDescription']?.toString(),
      systemCalendarLocation = map['systemCalendarLocation']?.toString(),
      systemCalendarSourceStartMs = (map['systemCalendarSourceStartMs'] as num?)
          ?.toInt(),
      systemCalendarSourceEndMs = (map['systemCalendarSourceEndMs'] as num?)
          ?.toInt() {
    id = map['id'];
    title = map['title'];
    site = map['site'];
    notes = map['notes'];
    startTimeMilliseconds = map['startTimeMilliseconds'];
    endTimeMilliseconds = map['endTimeMilliseconds'];
    // this.time = map['time'];
    isImportant = map['isImportant'] == 1 ? true : false;
    idAlarma = map['idAlarma'] is int
        ? map['idAlarma'] as int
        : int.tryParse(map['idAlarma']?.toString() ?? '');
    alarmaHora = map['alarmaHora'];
    alarmaTimestamp = map['alarmaTimestamp'] as int?;
    alarmaActivadaString = map['alarmaActivadaString'];
    isAlarmaCreated = map['isAlarmaCreated'] == 1 ? true : false;
  }

  Task.fromJson(Map<String, dynamic> json)
    : id = json['id'],
      title = json['title'],
      site = json['site'],
      notes = json['notes'],
      startTimeMilliseconds = json['startTimeMilliseconds'],
      endTimeMilliseconds = json['endTimeMilliseconds'],
      // this.time = map['time'];
      isImportant = json['isImportant'] == 1 ? true : false,
      idAlarma = json['idAlarma'] is int
          ? json['idAlarma'] as int
          : int.tryParse(json['idAlarma']?.toString() ?? ''),
      alarmaHora = json['alarmaHora'],
      alarmaTimestamp = json['alarmaTimestamp'] as int?,
      alarmaActivadaString = json['alarmaActivadaString'],
      isAlarmaCreated = json['isAlarmaCreated'] == 1 ? true : false,
      notificationMode = json['notificationMode']?.toString() == 'alarma'
          ? 'alarma'
          : 'notificacion',
      syncKey = json['syncKey']?.toString(),
      syncRevision = (json['syncRevision'] as num?)?.toInt(),
      isCompleted = json['isCompleted'] == 1 || json['isCompleted'] == true,
      recurrence = json['recurrence']?.toString() ?? '',
      latitude = (json['latitude'] as num?)?.toDouble(),
      longitude = (json['longitude'] as num?)?.toDouble(),
      categorias = decodeCategorias(json['categorias']),
      systemCalendarId = (json['systemCalendarId'] as num?)?.toInt(),
      systemCalendarEventId = json['systemCalendarEventId']?.toString(),
      systemCalendarOccurrenceStartMs =
          (json['systemCalendarOccurrenceStartMs'] as num?)?.toInt(),
      systemCalendarTitle = json['systemCalendarTitle']?.toString(),
      systemCalendarDescription = json['systemCalendarDescription']?.toString(),
      systemCalendarLocation = json['systemCalendarLocation']?.toString(),
      systemCalendarSourceStartMs =
          (json['systemCalendarSourceStartMs'] as num?)?.toInt(),
      systemCalendarSourceEndMs = (json['systemCalendarSourceEndMs'] as num?)
          ?.toInt();

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'notes': notes,
      'site': site,
      'startTimeMilliseconds': startTimeMilliseconds,
      'endTimeMilliseconds': endTimeMilliseconds,
      'isImportant': isImportant,
      'idAlarma': idAlarma,
      'alarmaHora': alarmaHora,
      'alarmaTimestamp': alarmaTimestamp,
      'alarmaActivadaString': alarmaActivadaString,
      'isAlarmaCreated': isAlarmaCreated,
      'notificationMode': notificationMode,
      'syncKey': syncKey,
      'syncRevision': syncRevision ?? 0,
      'isCompleted': isCompleted,
      'recurrence': recurrence,
      'latitude': latitude,
      'longitude': longitude,
      'categorias': categorias,
      'systemCalendarId': systemCalendarId,
      'systemCalendarEventId': systemCalendarEventId,
      'systemCalendarOccurrenceStartMs': systemCalendarOccurrenceStartMs,
      'systemCalendarTitle': systemCalendarTitle,
      'systemCalendarDescription': systemCalendarDescription,
      'systemCalendarLocation': systemCalendarLocation,
      'systemCalendarSourceStartMs': systemCalendarSourceStartMs,
      'systemCalendarSourceEndMs': systemCalendarSourceEndMs,
    };
  }

  @override
  String toString() {
    return 'Travel '
        '{id: $id, '
        'title: $title, '
        'site: $site, '
        'notes: $notes, '
        'startTimeMilliseconds: $startTimeMilliseconds, '
        'endTimeMilliseconds: $endTimeMilliseconds, '
        'isImportant: $isImportant, '
        'idAlarma: $idAlarma, '
        'alarmaHora: $alarmaHora, '
        'alarmaTimestamp: $alarmaTimestamp, '
        'alarmaActivadaString: $alarmaActivadaString, '
        'isAlarmaCreated: $isAlarmaCreated, '
        'notificationMode: $notificationMode}, '
        '';
  }
}
