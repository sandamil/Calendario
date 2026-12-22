import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class WeatherLocation {
  const WeatherLocation({
    required this.name,
    required this.country,
    required this.admin1,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String country;
  final String admin1;
  final double latitude;
  final double longitude;

  String get displayName {
    final parts = [name, admin1, country].where((p) => p.trim().isNotEmpty);
    return parts.join(', ');
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'country': country,
    'admin1': admin1,
    'latitude': latitude,
    'longitude': longitude,
  };

  factory WeatherLocation.fromJson(Map<String, dynamic> json) =>
      WeatherLocation(
        name: json['name']?.toString() ?? '',
        country: json['country']?.toString() ?? '',
        admin1: json['admin1']?.toString() ?? '',
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      );
}

class DailyForecast {
  const DailyForecast({
    required this.date,
    required this.code,
    required this.tempMax,
    required this.tempMin,
    this.precipitationProbability,
  });

  final DateTime date;
  final int code;
  final double tempMax;
  final double tempMin;
  final int? precipitationProbability;
}

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.location,
    required this.fetchedAt,
    required this.temperature,
    required this.code,
    required this.daily,
  });

  final WeatherLocation location;
  final DateTime fetchedAt;
  final double? temperature;
  final int? code;
  final List<DailyForecast> daily;

  DailyForecast? forDate(DateTime date) {
    for (final day in daily) {
      if (day.date.year == date.year &&
          day.date.month == date.month &&
          day.date.day == date.day) {
        return day;
      }
    }
    return null;
  }
}

/// Meteorología con Open-Meteo (gratuito, sin clave). Se cachea en el
/// dispositivo 3 horas y se guarda un resumen para el widget.
class WeatherService {
  WeatherService._();
  static final WeatherService instance = WeatherService._();

  static const _locationKey = 'tiempo_ubicacion_v1';
  static const _cacheKey = 'tiempo_cache_v1';
  static const _widgetKey = 'tiempo_widget_v1';
  static const _cacheTtl = Duration(hours: 3);

  static const defaultLocation = WeatherLocation(
    name: 'Vila-real',
    country: 'España',
    admin1: 'Comunitat Valenciana',
    latitude: 39.9373,
    longitude: -0.0516,
  );

  Future<WeatherLocation> location() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_locationKey);
    if (raw == null || raw.isEmpty) return defaultLocation;
    try {
      return WeatherLocation.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return defaultLocation;
    }
  }

  Future<void> setLocation(WeatherLocation location) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_locationKey, jsonEncode(location.toJson()));
    await prefs.remove(_cacheKey);
  }

  Future<List<WeatherLocation>> searchLocations(String query) async {
    final text = query.trim();
    if (text.isEmpty) return const [];
    try {
      final uri = Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search'
        '?name=${Uri.encodeQueryComponent(text)}&count=5&language=es&format=json',
      );
      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return const [];
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final results = (decoded['results'] as List?) ?? const [];
      return results
          .whereType<Map>()
          .map((e) => WeatherLocation.fromJson(Map<String, dynamic>.from(e)))
          .where((loc) => loc.name.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<WeatherSnapshot?> forecast({bool forceRefresh = false}) async {
    final loc = await location();
    final prefs = await SharedPreferences.getInstance();
    if (!forceRefresh) {
      final cached = _readCache(prefs, loc);
      if (cached != null) return cached;
    }
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${loc.latitude}&longitude=${loc.longitude}'
        '&current=temperature_2m,weather_code'
        '&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max'
        '&timezone=auto&forecast_days=16',
      );
      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return _readCache(prefs, loc);
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final snapshot = _parseForecast(decoded, loc, DateTime.now());
      await _saveCache(prefs, snapshot);
      return snapshot;
    } catch (error) {
      debugPrint('[TIEMPO] No se pudo obtener la previsión: $error');
      return _readCache(prefs, loc);
    }
  }

  static WeatherSnapshot _parseForecast(
    Map<String, dynamic> decoded,
    WeatherLocation loc,
    DateTime fetchedAt,
  ) {
    final current = decoded['current'] as Map? ?? const {};
    final daily = decoded['daily'] as Map? ?? const {};
    final dates = (daily['time'] as List?) ?? const [];
    final codes = (daily['weather_code'] as List?) ?? const [];
    final maxs = (daily['temperature_2m_max'] as List?) ?? const [];
    final mins = (daily['temperature_2m_min'] as List?) ?? const [];
    final probs =
        (daily['precipitation_probability_max'] as List?) ?? const [];
    final days = <DailyForecast>[];
    for (var i = 0; i < dates.length; i++) {
      final date = DateTime.tryParse(dates[i].toString());
      if (date == null) continue;
      days.add(
        DailyForecast(
          date: DateTime(date.year, date.month, date.day),
          code: (codes.elementAtOrNull(i) as num?)?.toInt() ?? 0,
          tempMax: (maxs.elementAtOrNull(i) as num?)?.toDouble() ?? 0,
          tempMin: (mins.elementAtOrNull(i) as num?)?.toDouble() ?? 0,
          precipitationProbability:
              (probs.elementAtOrNull(i) as num?)?.toInt(),
        ),
      );
    }
    return WeatherSnapshot(
      location: loc,
      fetchedAt: fetchedAt,
      temperature: (current['temperature_2m'] as num?)?.toDouble(),
      code: (current['weather_code'] as num?)?.toInt(),
      daily: days,
    );
  }

  WeatherSnapshot? _readCache(SharedPreferences prefs, WeatherLocation loc) {
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final fetchedAt = DateTime.tryParse(decoded['fetchedAt']?.toString() ?? '');
      if (fetchedAt == null) return null;
      if (DateTime.now().difference(fetchedAt) > _cacheTtl) return null;
      final cachedLoc = WeatherLocation.fromJson(
        Map<String, dynamic>.from(decoded['location'] as Map),
      );
      if ((cachedLoc.latitude - loc.latitude).abs() > 0.001 ||
          (cachedLoc.longitude - loc.longitude).abs() > 0.001) {
        return null;
      }
      final dailyDecoded = (decoded['daily'] as List?) ?? const [];
      final daily = dailyDecoded.whereType<Map>().map((e) {
        final map = Map<String, dynamic>.from(e);
        final date = DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime(2000);
        return DailyForecast(
          date: date,
          code: (map['code'] as num?)?.toInt() ?? 0,
          tempMax: (map['tempMax'] as num?)?.toDouble() ?? 0,
          tempMin: (map['tempMin'] as num?)?.toDouble() ?? 0,
          precipitationProbability:
              (map['precipitationProbability'] as num?)?.toInt(),
        );
      }).toList();
      return WeatherSnapshot(
        location: cachedLoc,
        fetchedAt: fetchedAt,
        temperature: (decoded['temperature'] as num?)?.toDouble(),
        code: (decoded['code'] as num?)?.toInt(),
        daily: daily,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache(
    SharedPreferences prefs,
    WeatherSnapshot snapshot,
  ) async {
    await prefs.setString(
      _cacheKey,
      jsonEncode({
        'fetchedAt': snapshot.fetchedAt.toIso8601String(),
        'location': snapshot.location.toJson(),
        'temperature': snapshot.temperature,
        'code': snapshot.code,
        'daily': snapshot.daily
            .map(
              (d) => {
                'date':
                    '${d.date.year.toString().padLeft(4, '0')}-'
                    '${d.date.month.toString().padLeft(2, '0')}-'
                    '${d.date.day.toString().padLeft(2, '0')}',
                'code': d.code,
                'tempMax': d.tempMax,
                'tempMin': d.tempMin,
                'precipitationProbability': d.precipitationProbability,
              },
            )
            .toList(),
      }),
    );
    // Resumen para el widget de inicio (lo lee el provider nativo).
    final today = DateTime.now();
    DailyForecast? todayForecast;
    for (final day in snapshot.daily) {
      if (day.date.year == today.year &&
          day.date.month == today.month &&
          day.date.day == today.day) {
        todayForecast = day;
        break;
      }
    }
    await prefs.setString(
      _widgetKey,
      jsonEncode({
        'temp': snapshot.temperature,
        'code': snapshot.code ?? todayForecast?.code,
        'max': todayForecast?.tempMax,
        'min': todayForecast?.tempMin,
        'place': snapshot.location.name,
      }),
    );
  }

  static String emojiForCode(int code) => switch (code) {
    0 => '☀️',
    1 || 2 => '🌤️',
    3 => '☁️',
    45 || 48 => '🌫️',
    51 || 53 || 55 || 56 || 57 || 61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 =>
      '🌧️',
    71 || 73 || 75 || 77 || 85 || 86 => '❄️',
    95 || 96 || 99 => '⛈️',
    _ => '🌡️',
  };

  static String labelForCode(int code) => switch (code) {
    0 => 'Despejado',
    1 => 'Mayormente despejado',
    2 => 'Parcialmente nublado',
    3 => 'Nublado',
    45 || 48 => 'Niebla',
    51 || 53 || 55 => 'Llovizna',
    56 || 57 => 'Llovizna helada',
    61 || 63 || 65 => 'Lluvia',
    66 || 67 => 'Lluvia helada',
    71 || 73 || 75 => 'Nieve',
    77 => 'Granos de nieve',
    80 || 81 || 82 => 'Chubascos',
    85 || 86 => 'Chubascos de nieve',
    95 => 'Tormenta',
    96 || 99 => 'Tormenta con granizo',
    _ => 'Tiempo variable',
  };
}
