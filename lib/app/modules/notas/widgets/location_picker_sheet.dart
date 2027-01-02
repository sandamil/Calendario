import 'package:calendario2/app/components/calendar_page.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:calendario2/app/modules/notas/services/location_service.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Abre el selector de ubicación: texto manual, búsqueda en OpenStreetMap,
/// punto en el mapa, favoritas y recientes. Devuelve la elegida o null.
Future<SavedLocation?> showLocationPicker(
  BuildContext context, {
  String? initialText,
  double? latitude,
  double? longitude,
}) {
  return showModalBottomSheet<SavedLocation>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _LocationPickerSheet(
      initialText: initialText,
      initialLatitude: latitude,
      initialLongitude: longitude,
    ),
  );
}

/// Abre el selector y, si se elige algo, lo entrega a [onPicked].
Future<void> pickLocationFor(
  BuildContext context, {
  String? initialText,
  double? latitude,
  double? longitude,
  required ValueChanged<SavedLocation> onPicked,
}) async {
  final location = await showLocationPicker(
    context,
    initialText: initialText,
    latitude: latitude,
    longitude: longitude,
  );
  if (location != null) onPicked(location);
}

/// Menú para abrir una ubicación en la app de mapas elegida (con fallback
/// al navegador si la app no está instalada).
Future<void> showNavigationOptions(
  BuildContext context, {
  String? text,
  double? latitude,
  double? longitude,
}) async {
  final app = await showModalBottomSheet<NavigationApp>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const CalendarMark(Icons.map_outlined),
            title: const Text('App de mapas predeterminada'),
            onTap: () =>
                Navigator.of(sheetContext).pop(NavigationApp.defaultMaps),
          ),
          ListTile(
            leading: const Icon(Icons.place_outlined),
            title: const Text('Google Maps'),
            onTap: () =>
                Navigator.of(sheetContext).pop(NavigationApp.googleMaps),
          ),
          ListTile(
            leading: const Icon(Icons.navigation_outlined),
            title: const Text('Waze'),
            onTap: () => Navigator.of(sheetContext).pop(NavigationApp.waze),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (app == null || !context.mounted) return;
  final opened = await LocationService.openNavigation(
    app,
    text: text,
    latitude: latitude,
    longitude: longitude,
  );
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No se ha podido abrir ninguna app de mapas'),
      ),
    );
  }
}

// --- Conversión de coordenadas a píxeles del mundo (tiles OSM) -----------

double _worldSize(int zoom) => 256.0 * math.pow(2, zoom).toDouble();

({double x, double y}) latLngToWorldPx(double lat, double lng, int zoom) {
  final size = _worldSize(zoom);
  final latRad = lat * math.pi / 180;
  final x = (lng + 180) / 360 * size;
  final y =
      (1 - math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) /
      2 *
      size;
  return (x: x, y: y);
}

({double lat, double lng}) worldToLatLngPx(double x, double y, int zoom) {
  final size = _worldSize(zoom);
  final lng = x / size * 360 - 180;
  final n = math.pi * (1 - 2 * y / size);
  final lat = 180 / math.pi * math.atan(0.5 * (math.exp(n) - math.exp(-n)));
  return (lat: lat, lng: lng);
}

/// Mini-mapa con tiles públicos de OpenStreetMap: arrastrar para mover,
/// tocar para fijar el punto, botones +/- para el zoom.
class _MiniOsMap extends StatefulWidget {
  const _MiniOsMap({
    required this.initialLatitude,
    required this.initialLongitude,
    required this.onPointChanged,
  });

  final double? initialLatitude;
  final double? initialLongitude;
  final ValueChanged<({double lat, double lng})> onPointChanged;

  @override
  State<_MiniOsMap> createState() => _MiniOsMapState();
}

class _MiniOsMapState extends State<_MiniOsMap> {
  static const _defaultLat = 40.4168;
  static const _defaultLng = -3.7038;

  int _zoom = 15;
  late double _centerLat;
  late double _centerLng;
  ({double lat, double lng})? _selected;

  @override
  void initState() {
    super.initState();
    _centerLat = widget.initialLatitude ?? _defaultLat;
    _centerLng = widget.initialLongitude ?? _defaultLng;
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _selected = (lat: _centerLat, lng: _centerLng);
    }
  }

  void _setZoom(int zoom) {
    setState(() => _zoom = zoom.clamp(3, 18));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 240.h,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.r),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final center = latLngToWorldPx(_centerLat, _centerLng, _zoom);
            final leftWorld = center.x - width / 2;
            final topWorld = center.y - height / 2;
            final tiles = <Widget>[];
            final startTileX = (leftWorld / 256).floor();
            final endTileX = ((leftWorld + width) / 256).floor();
            final startTileY = (topWorld / 256).floor();
            final endTileY = ((topWorld + height) / 256).floor();
            final maxTile = math.pow(2, _zoom).toInt() - 1;
            for (var tx = startTileX; tx <= endTileX; tx++) {
              for (var ty = startTileY; ty <= endTileY; ty++) {
                if (ty < 0 || ty > maxTile) continue;
                final wrappedX =
                    ((tx % (maxTile + 1)) + (maxTile + 1)) % (maxTile + 1);
                tiles.add(
                  Positioned(
                    left: tx * 256.0 - leftWorld,
                    top: ty * 256.0 - topWorld,
                    width: 256,
                    height: 256,
                    child: Image.network(
                      'https://tile.openstreetmap.org/$_zoom/$wrappedX/$ty.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const ColoredBox(color: Color(0xFFE8E8E8)),
                    ),
                  ),
                );
              }
            }
            return GestureDetector(
              onPanUpdate: (details) {
                final next = worldToLatLngPx(
                  center.x - details.delta.dx,
                  center.y - details.delta.dy,
                  _zoom,
                );
                setState(() {
                  _centerLat = next.lat.clamp(-85.0, 85.0);
                  _centerLng = next.lng;
                });
              },
              onTapUp: (details) {
                final point = worldToLatLngPx(
                  leftWorld + details.localPosition.dx,
                  topWorld + details.localPosition.dy,
                  _zoom,
                );
                setState(() {
                  _selected = point;
                  _centerLat = point.lat;
                  _centerLng = point.lng;
                });
                widget.onPointChanged(point);
              },
              child: Stack(
                children: [
                  ...tiles,
                  if (_selected != null)
                    Positioned(
                      left:
                          latLngToWorldPx(
                            _selected!.lat,
                            _selected!.lng,
                            _zoom,
                          ).x -
                          leftWorld -
                          14,
                      top:
                          latLngToWorldPx(
                            _selected!.lat,
                            _selected!.lng,
                            _zoom,
                          ).y -
                          topWorld -
                          34,
                      child: const Icon(
                        Icons.location_on,
                        color: Colors.red,
                        size: 34,
                      ),
                    ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Column(
                      children: [
                        _mapButton(Icons.add, () => _setZoom(_zoom + 1)),
                        SizedBox(height: 6.h),
                        _mapButton(Icons.remove, () => _setZoom(_zoom - 1)),
                      ],
                    ),
                  ),
                  const Positioned(
                    left: 6,
                    bottom: 4,
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 9, color: Colors.black54),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _mapButton(IconData icon, VoidCallback onPressed) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        icon: Icon(icon, size: 18),
        visualDensity: VisualDensity.compact,
        onPressed: onPressed,
      ),
    );
  }
}

class _LocationPickerSheet extends StatefulWidget {
  const _LocationPickerSheet({
    this.initialText,
    this.initialLatitude,
    this.initialLongitude,
  });

  final String? initialText;
  final double? initialLatitude;
  final double? initialLongitude;

  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  final _manualController = TextEditingController();
  final _searchController = TextEditingController();

  List<SavedLocation> _recents = const [];
  List<SavedLocation> _favorites = const [];
  List<SavedLocation> _results = const [];
  bool _searching = false;
  bool _showMap = false;
  ({double lat, double lng})? _point;

  @override
  void initState() {
    super.initState();
    _manualController.text = widget.initialText ?? '';
    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _point = (lat: widget.initialLatitude!, lng: widget.initialLongitude!);
    }
    unawaited(_loadSaved());
  }

  @override
  void dispose() {
    _manualController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final recents = await LocationService.getRecents();
    final favorites = await LocationService.getFavorites();
    if (!mounted) return;
    setState(() {
      _recents = recents;
      _favorites = favorites;
    });
  }

  Future<void> _pick(SavedLocation location) async {
    await LocationService.recordRecent(location);
    if (!mounted) return;
    Navigator.of(context).pop(location);
  }

  Future<void> _toggleFavorite(SavedLocation location) async {
    final updated = await LocationService.toggleFavorite(location);
    if (!mounted) return;
    setState(() => _favorites = updated);
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    setState(() {
      _searching = true;
      _results = const [];
    });
    try {
      final results = await LocationService.searchPlaces(query);
      if (!mounted) return;
      setState(() {
        _results = results;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _results = const [];
        _searching = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo buscar la ubicación')),
      );
    }
  }

  Future<void> _confirmPoint() async {
    final point = _point;
    if (point == null) return;
    final location = await LocationService.reverseGeocode(point.lat, point.lng);
    if (!mounted) return;
    await _pick(
      location ??
          SavedLocation(
            name: 'Ubicación en el mapa',
            address:
                '${point.lat.toStringAsFixed(5)}, ${point.lng.toStringAsFixed(5)}',
            latitude: point.lat,
            longitude: point.lng,
          ),
    );
  }

  Widget _locationTile(SavedLocation location, {required bool saved}) {
    final isFavorite = _favorites.contains(location);
    return CalendarCard(
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        leading: CalendarMark(
          saved ? Icons.star_rounded : Icons.history_rounded,
          color: saved ? Colors.amber.shade700 : primaryColor,
        ),
        title: Text(location.name),
        subtitle: Text(
          [
            if (location.address != null && location.address!.isNotEmpty)
              location.address!,
            if (location.hasCoordinates)
              '${location.latitude!.toStringAsFixed(5)}, ${location.longitude!.toStringAsFixed(5)}',
          ].join(' · '),
        ),
        trailing: IconButton(
          tooltip: isFavorite ? 'Quitar de favoritas' : 'Añadir a favoritas',
          icon: Icon(
            isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
            color: isFavorite ? Colors.amber.shade700 : null,
          ),
          onPressed: () => _toggleFavorite(location),
        ),
        onTap: () => _pick(location),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CalendarPage(
      child: SafeArea(
        child: AnimatedPadding(
          duration: CalendarSurfaces.motion(context),
          padding: EdgeInsets.fromLTRB(
            16,
            4,
            16,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ubicación',
                  style: TextStyle(
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                SizedBox(height: 10.h),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _manualController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Escribe una ubicación',
                          prefixIcon: Icon(Icons.edit_location_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    FilledButton(
                      onPressed: () {
                        final text = _manualController.text.trim();
                        if (text.isEmpty) return;
                        _pick(SavedLocation(name: text));
                      },
                      child: const Text('Usar texto'),
                    ),
                  ],
                ),
                SizedBox(height: 14.h),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Buscar dirección o establecimiento',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onSubmitted: (_) => _search(),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    FilledButton(
                      onPressed: _searching ? null : _search,
                      child: _searching
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Buscar'),
                    ),
                  ],
                ),
                for (final result in _results)
                  _locationTile(result, saved: false),
                SizedBox(height: 10.h),
                OutlinedButton.icon(
                  onPressed: () => setState(() => _showMap = !_showMap),
                  icon: Icon(_showMap ? Icons.map : Icons.map_outlined),
                  label: Text(
                    _showMap ? 'Ocultar el mapa' : 'Elegir un punto en el mapa',
                  ),
                ),
                if (_showMap) ...[
                  SizedBox(height: 8.h),
                  _MiniOsMap(
                    initialLatitude: _point?.lat ?? widget.initialLatitude,
                    initialLongitude: _point?.lng ?? widget.initialLongitude,
                    onPointChanged: (point) => setState(() => _point = point),
                  ),
                  SizedBox(height: 6.h),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _point == null
                              ? 'Toca el mapa para fijar el punto'
                              : 'Punto: ${_point!.lat.toStringAsFixed(5)}, ${_point!.lng.toStringAsFixed(5)}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      FilledButton(
                        onPressed: _point == null ? null : _confirmPoint,
                        child: const Text('Confirmar punto'),
                      ),
                    ],
                  ),
                ],
                if (_favorites.isNotEmpty) ...[
                  SizedBox(height: 14.h),
                  const Text(
                    'Favoritas',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  for (final fav in _favorites) _locationTile(fav, saved: true),
                ],
                if (_recents.isNotEmpty) ...[
                  SizedBox(height: 14.h),
                  const Text(
                    'Recientes',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  for (final recent in _recents)
                    _locationTile(recent, saved: false),
                ],
                SizedBox(height: 8.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
