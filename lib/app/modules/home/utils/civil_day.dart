/// Los días de TableCalendar son etiquetas UTC. No convertirlas como instantes.
DateTime civilDay(DateTime d, [int delta = 0]) =>
    DateTime(d.year, d.month, d.day + delta);

final calendarFirst = DateTime(2000);
final calendarLast = DateTime(2050, 12, 31);
DateTime calendarDay(DateTime d) {
  final date = civilDay(d);
  return date.isBefore(calendarFirst)
      ? calendarFirst
      : date.isAfter(calendarLast)
      ? calendarLast
      : date;
}

DateTime advanceCalendar(DateTime d, int days) =>
    calendarDay(civilDay(d, days));
