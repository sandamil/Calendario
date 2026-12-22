import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Festivo {
  const Festivo({
    required this.date,
    required this.name,
    required this.isRegional,
    required this.counties,
  });

  final DateTime date;
  final String name;
  final bool isRegional;
  final List<String> counties;

  Map<String, Object?> toJson() => {
    'date': _iso(date),
    'name': name,
    'global': !isRegional,
    'counties': counties,
  };

  factory Festivo.fromJson(Map<String, dynamic> json) {
    final parts = (json['date']?.toString() ?? '').split('-');
    final date = parts.length == 3 && parts.every((p) => int.tryParse(p) != null)
        ? DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]))
        : DateTime(2000);
    return Festivo(
      date: date,
      name: (json['localName'] ?? json['name'] ?? '').toString(),
      isRegional: json['global'] == false,
      counties: ((json['counties'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  static String _iso(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class EventoAnual {
  const EventoAnual({
    required this.id,
    required this.nombre,
    required this.mes,
    required this.dia,
    required this.tipo,
  });

  final String id;
  final String nombre;
  final int mes;
  final int dia;

  /// local | cumpleanos | santo | aniversario
  final String tipo;

  String get emoji => switch (tipo) {
    'cumpleanos' => '🎂',
    'santo' => '✨',
    'aniversario' => '💍',
    _ => '🏖️',
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'nombre': nombre,
    'mes': mes,
    'dia': dia,
    'tipo': tipo,
  };

  factory EventoAnual.fromJson(Map<String, dynamic> json) => EventoAnual(
    id: json['id']?.toString() ?? '',
    nombre: json['nombre']?.toString() ?? '',
    mes: (json['mes'] as num?)?.toInt() ?? 1,
    dia: (json['dia'] as num?)?.toInt() ?? 1,
    tipo: json['tipo']?.toString() ?? 'local',
  );

  DateTime occurrenceInYear(int year) {
    final lastDay = DateTime(year, mes + 1, 0).day;
    final day = dia > lastDay ? lastDay : dia;
    return DateTime(year, mes, day);
  }
}

class ComunidadOption {
  const ComunidadOption(this.code, this.nombre);
  final String code;
  final String nombre;
}

/// Festivos de España (nacionales + autonómicos) desde la API gratuita
/// Nager.Date (sin clave), con caché local por año, más eventos anuales
/// propios del usuario (festivos locales, cumpleaños, santos…).
class FestivosService {
  FestivosService._();
  static final FestivosService instance = FestivosService._();

  static const comunidades = <ComunidadOption>[
    ComunidadOption('', 'Toda España (solo nacionales)'),
    ComunidadOption('ES-AN', 'Andalucía'),
    ComunidadOption('ES-AR', 'Aragón'),
    ComunidadOption('ES-AS', 'Asturias'),
    ComunidadOption('ES-CB', 'Cantabria'),
    ComunidadOption('ES-CL', 'Castilla y León'),
    ComunidadOption('ES-CM', 'Castilla-La Mancha'),
    ComunidadOption('ES-CN', 'Canarias'),
    ComunidadOption('ES-CT', 'Cataluña'),
    ComunidadOption('ES-EX', 'Extremadura'),
    ComunidadOption('ES-GA', 'Galicia'),
    ComunidadOption('ES-IB', 'Illes Balears'),
    ComunidadOption('ES-MD', 'Madrid'),
    ComunidadOption('ES-MC', 'Región de Murcia'),
    ComunidadOption('ES-NC', 'Navarra'),
    ComunidadOption('ES-PV', 'País Vasco'),
    ComunidadOption('ES-RI', 'La Rioja'),
    ComunidadOption('ES-VC', 'Comunitat Valenciana'),
    ComunidadOption('ES-CE', 'Ceuta'),
    ComunidadOption('ES-ML', 'Melilla'),
  ];

  static const _subdivisionKey = 'festivos_comunidad_v1';
  static const _eventosKey = 'eventos_anuales_v1';
  static const _widgetCacheKey = 'festivos_widget_v1';

  Future<String> selectedSubdivision() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_subdivisionKey) ?? '';
  }

  Future<void> setSubdivision(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_subdivisionKey, code);
  }

  static List<Festivo> filterFestivos(List<Festivo> all, String subdivision) {
    if (subdivision.isEmpty) return all.where((f) => !f.isRegional).toList();
    return all
        .where((f) => !f.isRegional || f.counties.contains(subdivision))
        .toList();
  }

  Future<List<Festivo>> holidaysForYear(int year) async {
    final prefs = await SharedPreferences.getInstance();
    final cacheKey = 'festivos_cache_es_${year}_v1';
    final cached = prefs.getString(cacheKey);
    if (cached != null && cached.isNotEmpty) {
      try {
        final decoded = jsonDecode(cached) as List;
        return decoded
            .whereType<Map>()
            .map((e) => Festivo.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {
        // Caché corrupta: se vuelve a descargar.
      }
    }
    try {
      final response = await http
          .get(Uri.parse('https://date.nager.at/api/v3/PublicHolidays/$year/ES'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(response.body) as List;
      final holidays = decoded
          .whereType<Map>()
          .map((e) => Festivo.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      await prefs.setString(
        cacheKey,
        jsonEncode(holidays.map((f) => f.toJson()).toList()),
      );
      return holidays;
    } catch (_) {
      return const [];
    }
  }

  Future<List<EventoAnual>> customEvents() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_eventosKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((e) => EventoAnual.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCustomEvents(List<EventoAnual> events) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _eventosKey,
      jsonEncode(events.map((e) => e.toJson()).toList()),
    );
    await _updateWidgetCache();
  }

  /// Mapa fecha → nombres para el mes indicado (API filtrada + anuales).
  Future<Map<DateTime, List<String>>> holidaysForMonth(DateTime month) async {
    final subdivision = await selectedSubdivision();
    final all = await holidaysForYear(month.year);
    final filtered = filterFestivos(all, subdivision);
    final result = <DateTime, List<String>>{};
    for (final festivo in filtered) {
      if (festivo.date.month == month.month) {
        final day = DateTime(festivo.date.year, festivo.date.month, festivo.date.day);
        result.putIfAbsent(day, () => []).add(festivo.name);
      }
    }
    for (final evento in await customEvents()) {
      final occurrence = evento.occurrenceInYear(month.year);
      if (occurrence.month == month.month) {
        result.putIfAbsent(occurrence, () => []).add('${evento.emoji} ${evento.nombre}');
      }
    }
    final now = DateTime.now();
    if (month.year == now.year && month.month == now.month) {
      await _updateWidgetCache(filteredAll: all);
    }
    return result;
  }

  /// Deja en SharedPreferences el mapa fecha→nombre del año en curso para
  /// que el widget de inicio pueda pintar festivos sin red.
  Future<void> _updateWidgetCache({List<Festivo>? filteredAll}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final year = DateTime.now().year;
      final subdivision = await selectedSubdivision();
      final all = filteredAll ?? await holidaysForYear(year);
      final map = <String, String>{};
      for (final festivo in filterFestivos(all, subdivision)) {
        map[Festivo._iso(festivo.date)] = festivo.name;
      }
      for (final evento in await customEvents()) {
        final occurrence = evento.occurrenceInYear(year);
        map.putIfAbsent(
          Festivo._iso(occurrence),
          () => '${evento.emoji} ${evento.nombre}',
        );
      }
      await prefs.setString(_widgetCacheKey, jsonEncode(map));
    } catch (_) {
      // Si falla la caché del widget, el calendario sigue funcionando.
    }
  }
}
