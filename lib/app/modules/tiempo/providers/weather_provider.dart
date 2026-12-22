import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/weather_service.dart';

final weatherProvider = FutureProvider<WeatherSnapshot?>((ref) async {
  return WeatherService.instance.forecast();
});

final weatherLocationProvider = FutureProvider<WeatherLocation>((ref) async {
  return WeatherService.instance.location();
});
