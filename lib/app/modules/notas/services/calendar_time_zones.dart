import 'package:timezone/data/latest.dart' as data;

// initializeTimeZones restablece tz.local a UTC. Cargar una sola vez por isolate.
abstract final class CalendarTimeZones {
  static bool _ready = false;
  static void ensureInitialized() {
    if (_ready) return;
    data.initializeTimeZones();
    _ready = true;
  }
}
