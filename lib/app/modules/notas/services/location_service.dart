import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Ubicación elegida para el campo Ubicación de una nota: nombre/dirección
/// legibles y, cuando se eligió en mapa o búsqueda, coordenadas. Si solo
/// hay texto, las coordenadas son null y los mapas buscan por el texto.
class SavedLocation {
  final String name;
  final String? address;
  final double? latitude;
  final double? longitude;

  const SavedLocation({
    required this.name,
    this.address,
    this.latitude,
    this.longitude,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  /// Texto que queda en el campo Ubicación de la nota.
  String get displayText {
    final addr = address?.trim() ?? '';
    if (addr.isEmpty || addr == name.trim()) return name.trim();
    return '${name.trim()} · $addr';
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'address': address,
    'latitude': latitude,
    'longitude': longitude,
  };

  factory SavedLocation.fromJson(Map<String, dynamic> json) {
    return SavedLocation(
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  /// Identidad para deduplicar recientes/favoritas.
  String get dedupeKey =>
      '${name.trim().toLowerCase()}|${(address ?? '').trim().toLowerCase()}|'
      '${latitude?.toStringAsFixed(5) ?? ''}|${longitude?.toStringAsFixed(5) ?? ''}';

  @override
  bool operator ==(Object other) =>
      other is SavedLocation && other.dedupeKey == dedupeKey;

  @override
  int get hashCode => dedupeKey.hashCode;
}

enum NavigationApp { defaultMaps, googleMaps, waze }

/// Ubicaciones: búsqueda/geoinversión con Nominatim (OpenStreetMap,
/// gratuito y sin clave), recientes/favoritas en SharedPreferences y
/// apertura de navegación con fallback al navegador.
abstract class LocationService {
  static const _userAgent = 'CalendarioAjatsoft/3.1.0 (Android)';
  static const _recentsKey = 'ubicaciones_recientes_v1';
  static const _favoritesKey = 'ubicaciones_favoritas_v1';
  static const _maxRecents = 10;

  static const _headers = {'User-Agent': _userAgent, 'Accept-Language': 'es'};

  /// Busca direcciones/establecimientos en OpenStreetMap (Nominatim).
  static Future<List<SavedLocation>> searchPlaces(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'format': 'jsonv2',
      'limit': '8',
      'q': trimmed,
    });
    final response = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw Exception('Nominatim respondió ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return [
      for (final item in decoded)
        if (item is Map) _fromNominatim(item),
    ];
  }

  /// Geoinversión: nombre/dirección para unas coordenadas (punto del mapa).
  static Future<SavedLocation?> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': latitude.toString(),
        'lon': longitude.toString(),
      });
      final response = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final parsed = _fromNominatim(
          decoded,
          fallbackLat: latitude,
          fallbackLng: longitude,
        );
        return parsed;
      }
    } catch (error) {
      debugPrint('[UBICACION] Geoinversión no disponible: $error');
    }
    return SavedLocation(
      name: 'Ubicación en el mapa',
      address:
          '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
      latitude: latitude,
      longitude: longitude,
    );
  }

  static SavedLocation _fromNominatim(
    Map<dynamic, dynamic> item, {
    double? fallbackLat,
    double? fallbackLng,
  }) {
    final displayName = item['display_name']?.toString() ?? '';
    final parts = displayName.split(',').map((p) => p.trim()).toList();
    final name = parts.isNotEmpty && parts.first.isNotEmpty
        ? parts.first
        : displayName;
    final address = parts.length > 1 ? parts.sublist(1).join(', ') : null;
    return SavedLocation(
      name: name.isEmpty ? 'Ubicación' : name,
      address: address,
      latitude: double.tryParse(item['lat']?.toString() ?? '') ?? fallbackLat,
      longitude: double.tryParse(item['lon']?.toString() ?? '') ?? fallbackLng,
    );
  }

  // --- Recientes y favoritas -------------------------------------------

  static Future<List<SavedLocation>> _readList(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic>) SavedLocation.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> _writeList(String key, List<SavedLocation> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode([for (final item in items) item.toJson()]),
    );
  }

  static Future<List<SavedLocation>> getRecents() => _readList(_recentsKey);

  static Future<List<SavedLocation>> getFavorites() => _readList(_favoritesKey);

  static Future<bool> isFavorite(SavedLocation location) async {
    final favorites = await getFavorites();
    return favorites.contains(location);
  }

  /// Añade (o mueve al frente) una ubicación usada. Sin efecto si no hay
  /// ni coordenadas ni texto.
  static Future<void> recordRecent(SavedLocation location) async {
    if (location.displayText.isEmpty && !location.hasCoordinates) return;
    final recents = [...await getRecents()];
    recents.removeWhere((item) => item == location);
    recents.insert(0, location);
    await _writeList(_recentsKey, recents.take(_maxRecents).toList());
  }

  static Future<List<SavedLocation>> toggleFavorite(
    SavedLocation location,
  ) async {
    final favorites = [...await getFavorites()];
    if (favorites.contains(location)) {
      favorites.removeWhere((item) => item == location);
    } else {
      favorites.insert(0, location);
    }
    await _writeList(_favoritesKey, favorites);
    return favorites;
  }

  // --- Navegación --------------------------------------------------------

  static Uri googleMapsUrl({
    String? text,
    double? latitude,
    double? longitude,
  }) {
    final query = (latitude != null && longitude != null)
        ? '$latitude,$longitude'
        : (text ?? '');
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
  }

  static Uri wazeUrl({String? text, double? latitude, double? longitude}) {
    if (latitude != null && longitude != null) {
      return Uri.https('www.waze.com', '/ul', {
        'll': '$latitude,$longitude',
        'navigate': 'yes',
      });
    }
    return Uri.https('www.waze.com', '/ul', {
      'q': text ?? '',
      'navigate': 'yes',
    });
  }

  static Uri geoUri({String? text, double? latitude, double? longitude}) {
    if (latitude != null && longitude != null) {
      final query = text == null || text.isEmpty
          ? '$latitude,$longitude'
          : '$latitude,$longitude(${Uri.encodeComponent(text)})';
      return Uri.parse(
        'geo:$latitude,$longitude?q=${Uri.encodeComponent(query)}',
      );
    }
    return Uri.parse('geo:0,0?q=${Uri.encodeComponent(text ?? '')}');
  }

  /// Abre la navegación con la app elegida; si no está instalada o falla,
  /// cae a Google Maps en el navegador. Devuelve si algo se abrió.
  static Future<bool> openNavigation(
    NavigationApp app, {
    String? text,
    double? latitude,
    double? longitude,
  }) async {
    final attempts = <Uri>[];
    switch (app) {
      case NavigationApp.defaultMaps:
        attempts.add(
          geoUri(text: text, latitude: latitude, longitude: longitude),
        );
        attempts.add(
          googleMapsUrl(text: text, latitude: latitude, longitude: longitude),
        );
      case NavigationApp.googleMaps:
        attempts.add(
          googleMapsUrl(text: text, latitude: latitude, longitude: longitude),
        );
      case NavigationApp.waze:
        attempts.add(
          wazeUrl(text: text, latitude: latitude, longitude: longitude),
        );
        attempts.add(
          googleMapsUrl(text: text, latitude: latitude, longitude: longitude),
        );
    }
    for (final uri in attempts) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          return true;
        }
      } catch (error) {
        debugPrint('[UBICACION] No se pudo abrir $uri: $error');
      }
    }
    return false;
  }
}
