import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/providers/calendar_providers.dart';
import '../services/festivos_service.dart';

/// Festivos y eventos anuales del mes enfocado, para marcar el calendario.
final festivosPorDiaProvider = FutureProvider<Map<DateTime, List<String>>>((ref) async {
  final focused = ref.watch(focusedMonthProvider);
  return FestivosService.instance.holidaysForMonth(focused);
});
