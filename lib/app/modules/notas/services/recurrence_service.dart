import '../../../data/model/task_model.dart';

/// Expansión de ocurrencias para notas recurrentes (sin RRULE completo):
/// '', daily, weekly, monthly, yearly. Cada ocurrencia es una copia de la
/// serie con las fechas desplazadas (mismo id: abrirla edita la serie).
abstract class RecurrenceService {
  static const maxOccurrences = 400;
  static const _maxIterations = 5000;

  // Saltar años anteriores sin dividir horas locales en días de 24 horas.
  static int _first(DateTime base, DateTime from, String rule) {
    final days = DateTime.utc(
      from.year,
      from.month,
      from.day,
    ).difference(DateTime.utc(base.year, base.month, base.day)).inDays;
    final months = (from.year - base.year) * 12 + from.month - base.month;
    final k = switch (rule) {
      'daily' => days,
      'weekly' => days ~/ 7,
      'monthly' => months,
      'yearly' => from.year - base.year,
      _ => 0,
    };
    return k > 1 ? k - 1 : 0;
  }

  static const options = <String, String>{
    '': 'Sin repetir',
    'daily': 'Cada día',
    'weekly': 'Cada semana',
    'monthly': 'Cada mes',
    'yearly': 'Cada año',
  };

  static String labelFor(String recurrence) =>
      options[recurrence] ?? 'Sin repetir';

  static bool isRecurring(Task task) => task.recurrence.isNotEmpty;

  static List<Task> expand(
    Task base,
    DateTime windowStart,
    DateTime windowEnd,
  ) {
    final startMs = base.startTimeMilliseconds;
    if (startMs == null) return const [];
    final baseStart = DateTime.fromMillisecondsSinceEpoch(startMs);
    final durationMs =
        (base.endTimeMilliseconds ?? startMs + 3600000) - startMs;
    final result = <Task>[];
    final snapshot = base.recurrence.isEmpty
        ? null
        : base.seriesSnapshot ?? base.toMap();
    final first = _first(baseStart, windowStart, base.recurrence);
    for (var k = first; k < first + _maxIterations; k++) {
      final occurrenceStart = _occurrenceAt(baseStart, base.recurrence, k);
      if (!occurrenceStart.isBefore(windowEnd)) break;
      if (!occurrenceStart.isBefore(windowStart)) {
        result.add(
          _copyAt(base, occurrenceStart, durationMs)..seriesSnapshot = snapshot,
        );
        if (result.length >= maxOccurrences) break;
      }
      if (base.recurrence.isEmpty) break;
    }
    return result;
  }

  static List<Task> expandAll(
    Iterable<Task> tasks,
    DateTime windowStart,
    DateTime windowEnd,
  ) {
    return [for (final task in tasks) ...expand(task, windowStart, windowEnd)];
  }

  /// Primera ocurrencia en o después de [from] (para ordenar pendientes).
  static DateTime? nextOccurrenceStart(Task task, DateTime from) {
    final startMs = task.startTimeMilliseconds;
    if (startMs == null) return null;
    final baseStart = DateTime.fromMillisecondsSinceEpoch(startMs);
    if (task.recurrence.isEmpty) {
      return baseStart.isBefore(from) ? null : baseStart;
    }
    final first = _first(baseStart, from, task.recurrence);
    for (var k = first; k < first + _maxIterations; k++) {
      final occurrence = _occurrenceAt(baseStart, task.recurrence, k);
      if (!occurrence.isBefore(from)) return occurrence;
    }
    return null;
  }

  static DateTime _occurrenceAt(DateTime base, String recurrence, int k) {
    switch (recurrence) {
      case 'daily':
        return DateTime(
          base.year,
          base.month,
          base.day + k,
          base.hour,
          base.minute,
          base.second,
          base.millisecond,
        );
      case 'weekly':
        return DateTime(
          base.year,
          base.month,
          base.day + 7 * k,
          base.hour,
          base.minute,
          base.second,
          base.millisecond,
        );
      case 'monthly':
        final totalMonths = base.month - 1 + k;
        final year = base.year + totalMonths ~/ 12;
        final month = totalMonths % 12 + 1;
        final lastDay = DateTime(year, month + 1, 0).day;
        final day = base.day > lastDay ? lastDay : base.day;
        return DateTime(
          year,
          month,
          day,
          base.hour,
          base.minute,
          base.second,
          base.millisecond,
        );
      case 'yearly':
        final year = base.year + k;
        final lastDay = DateTime(year, base.month + 1, 0).day;
        final day = base.day > lastDay ? lastDay : base.day;
        return DateTime(
          year,
          base.month,
          day,
          base.hour,
          base.minute,
          base.second,
          base.millisecond,
        );
      default:
        return base;
    }
  }

  static Task _copyAt(Task base, DateTime start, int durationMs) {
    final custom = base.overrides?[start.millisecondsSinceEpoch];
    return Task(
      id: base.id,
      title: custom?.title ?? base.title,
      site: base.site,
      notes: custom?.body ?? base.notes,
      startTimeMilliseconds: start.millisecondsSinceEpoch,
      endTimeMilliseconds: start.millisecondsSinceEpoch + durationMs,
      isImportant: base.isImportant,
      idAlarma: base.idAlarma,
      alarmaHora: base.alarmaHora,
      alarmaTimestamp: base.alarmaTimestamp,
      alarmaActivadaString: base.alarmaActivadaString,
      isAlarmaCreated: base.isAlarmaCreated,
      notificationMode: base.notificationMode,
      syncKey: base.syncKey,
      syncRevision: base.syncRevision,
      isCompleted: base.isCompleted,
      recurrence: base.recurrence,
      latitude: base.latitude,
      longitude: base.longitude,
      systemCalendarId: base.systemCalendarId,
      systemCalendarEventId: base.systemCalendarEventId,
      systemCalendarOccurrenceStartMs: base.systemCalendarOccurrenceStartMs,
      systemCalendarTitle: base.systemCalendarTitle,
      systemCalendarDescription: base.systemCalendarDescription,
      systemCalendarLocation: base.systemCalendarLocation,
      systemCalendarSourceStartMs: base.systemCalendarSourceStartMs,
      systemCalendarSourceEndMs: base.systemCalendarSourceEndMs,
    )..overrides = base.overrides;
  }
}
