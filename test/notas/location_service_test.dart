import 'package:calendario2/app/modules/notas/services/location_service.dart';
import 'package:calendario2/app/modules/notas/widgets/location_picker_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SavedLocation', () {
    test('displayText combina nombre y dirección sin duplicar', () {
      expect(
        const SavedLocation(
          name: 'Bar Manolo',
          address: 'Calle Mayor 1',
        ).displayText,
        'Bar Manolo · Calle Mayor 1',
      );
      expect(
        const SavedLocation(
          name: 'Bar Manolo',
          address: 'Bar Manolo',
        ).displayText,
        'Bar Manolo',
      );
      expect(const SavedLocation(name: 'Casa').displayText, 'Casa');
    });

    test('toJson/fromJson conserva coordenadas y texto', () {
      const loc = SavedLocation(
        name: 'Museo',
        address: 'Plaza 2',
        latitude: 40.4168,
        longitude: -3.7038,
      );
      final restored = SavedLocation.fromJson(loc.toJson());
      expect(restored, loc);
      expect(restored.hasCoordinates, isTrue);
      expect(const SavedLocation(name: 'Casa').hasCoordinates, isFalse);
    });
  });

  group('URLs de navegación', () {
    test('con coordenadas usan lat/lng', () {
      final google = LocationService.googleMapsUrl(
        text: 'Casa',
        latitude: 40.4168,
        longitude: -3.7038,
      );
      expect(google.toString(), contains('query=40.4168%2C-3.7038'));

      final waze = LocationService.wazeUrl(
        latitude: 40.4168,
        longitude: -3.7038,
      );
      expect(waze.toString(), contains('ll=40.4168%2C-3.7038'));
      expect(waze.toString(), contains('navigate=yes'));

      final geo = LocationService.geoUri(
        text: 'Casa',
        latitude: 40.4168,
        longitude: -3.7038,
      );
      expect(geo.toString(), startsWith('geo:40.4168,-3.7038'));
    });

    test('sin coordenadas buscan por el texto (notas antiguas)', () {
      final google = LocationService.googleMapsUrl(
        text: 'Calle Mayor 1, Valencia',
      );
      expect(google.toString(), contains('Calle+Mayor'));
      expect(google.toString(), contains('Valencia'));

      final waze = LocationService.wazeUrl(text: 'Calle Mayor 1');
      expect(waze.toString(), contains('q=Calle+Mayor'));

      final geo = LocationService.geoUri(text: 'Calle Mayor 1');
      expect(geo.toString(), startsWith('geo:0,0?q='));
      expect(geo.toString(), contains('Calle%20Mayor'));
    });
  });

  group('recientes y favoritas', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('recordRecent guarda, mueve al frente y limita a 10', () async {
      for (var i = 0; i < 12; i++) {
        await LocationService.recordRecent(SavedLocation(name: 'L$i'));
      }
      var recents = await LocationService.getRecents();
      expect(recents.length, 10);
      expect(recents.first.name, 'L11');

      await LocationService.recordRecent(const SavedLocation(name: 'L5'));
      recents = await LocationService.getRecents();
      expect(recents.first.name, 'L5');
      expect(recents.length, 10);
    });

    test('toggleFavorite añade y quita', () async {
      const loc = SavedLocation(
        name: 'Casa',
        latitude: 40.4168,
        longitude: -3.7038,
      );
      expect(await LocationService.isFavorite(loc), isFalse);

      var favorites = await LocationService.toggleFavorite(loc);
      expect(favorites, contains(loc));
      expect(await LocationService.isFavorite(loc), isTrue);

      favorites = await LocationService.toggleFavorite(loc);
      expect(favorites, isNot(contains(loc)));
    });
  });

  group('mini-mapa OSM: conversión lat/lng <-> píxeles', () {
    test('ida y vuelta conserva coordenadas en varios zooms', () {
      for (final zoom in [3, 10, 15, 18]) {
        final px = latLngToWorldPx(40.4168, -3.7038, zoom);
        final back = worldToLatLngPx(px.x, px.y, zoom);
        expect(back.lat, closeTo(40.4168, 1e-6));
        expect(back.lng, closeTo(-3.7038, 1e-6));
      }
    });

    test('el origen (0,0) cae en el centro del mundo', () {
      final px = latLngToWorldPx(0, 0, 1);
      expect(px.x, 256);
      expect(px.y, closeTo(256, 1e-6));
    });
  });
}
