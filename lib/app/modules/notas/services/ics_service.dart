import 'calendar_time_zones.dart';

import 'package:timezone/timezone.dart' as tz;

import '../../../data/model/task_model.dart';

/// Importación/exportación iCalendar (.ics) de notas/eventos.
///
/// Cada VEVENT importado se convierte en una nota (título, ubicación,
/// descripción y fechas). Conserva frecuencias simples sin excepciones.
abstract class IcsService {
  static String exportTasks(List<Task> tasks, {bool includeReminders = false}) {
    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Calendario Turnos//NOTAS//ES',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
    ];
    final stamp = _formatUtc(DateTime.now());
    for (final task in tasks) {
      final startMs = task.startTimeMilliseconds;
      if (startMs == null) continue;
      final start = DateTime.fromMillisecondsSinceEpoch(startMs, isUtc: true);
      final endMs = task.endTimeMilliseconds ?? startMs + 3600000;
      final end = DateTime.fromMillisecondsSinceEpoch(endMs, isUtc: true);
      final uid = (task.syncKey != null && task.syncKey!.isNotEmpty)
          ? task.syncKey!
          : 'nota-${task.id ?? startMs}';
      lines.addAll([
        'BEGIN:VEVENT',
        'UID:$uid@calendario-turnos',
        'DTSTAMP:$stamp',
        'DTSTART:${_formatUtc(start)}',
        'DTEND:${_formatUtc(end)}',
        if (_rules.contains(task.recurrence))
          'RRULE:FREQ=${task.recurrence.toUpperCase()}',
        'SUMMARY:${_escape(task.title?.trim().isNotEmpty == true ? task.title! : 'Nota')}',
        if ((task.notes ?? '').trim().isNotEmpty)
          'DESCRIPTION:${_escape(task.notes!.trim())}',
        if ((task.site ?? '').trim().isNotEmpty)
          'LOCATION:${_escape(task.site!.trim())}',
        if (includeReminders &&
            !task.isCompleted &&
            task.isAlarmaCreated == true &&
            task.alarmaTimestamp != null) ...[
          'BEGIN:VALARM',
          'ACTION:DISPLAY',
          'DESCRIPTION:Recordatorio',
          _alarmTrigger(task.alarmaTimestamp! - startMs),
          'END:VALARM',
        ],
        'END:VEVENT',
      ]);
    }
    lines.add('END:VCALENDAR');
    return '${lines.join('\r\n')}\r\n';
  }

  static String _alarmTrigger(int offset) {
    final seconds = offset ~/ 1000;
    return 'TRIGGER:${seconds < 0 ? '-' : ''}PT${seconds.abs()}S';
  }

  static const _rules = {'daily', 'weekly', 'monthly', 'yearly'};
  static List<Task> importTasks(String content, {List<String>? warnings}) {
    if (content.toUpperCase().contains('TZID=')) {
      CalendarTimeZones.ensureInitialized();
    }
    final lines = _unfold(content);
    final tasks = <Task>[];
    Map<String, String>? current;
    var inAlarm = false;
    for (final line in lines) {
      if (line == 'BEGIN:VALARM') {
        inAlarm = true;
        continue;
      }
      if (line == 'END:VALARM') {
        inAlarm = false;
        continue;
      }
      if (inAlarm && line != 'END:VEVENT') continue;
      if (line == 'END:VEVENT') inAlarm = false;
      if (line == 'BEGIN:VEVENT') {
        current = {};
      } else if (line == 'END:VEVENT') {
        final event = current;
        current = null;
        if (event == null) continue;
        final rule = event['RRULE']?.toLowerCase();
        if (event.containsKey('EXDATE') ||
            event.containsKey('RDATE') ||
            event.containsKey('RECURRENCE-ID') ||
            (rule != null && !_rules.any((r) => rule == 'freq=$r'))) {
          warnings?.add(
            'Solo se importará la fecha indicada de ${event["SUMMARY"] ?? "un evento"} por tener una regla compleja o excepciones.',
          );
          event.remove('RRULE');
        }
        final task = _taskFromEvent(event);
        if (task == null) {
          warnings?.add('Se omitió un evento sin fecha válida.');
        }
        if (task != null) tasks.add(task);
      } else if (current != null) {
        final separator = line.indexOf(':');
        if (separator <= 0) continue;
        final rawKey = line.substring(0, separator);
        final key = rawKey.split(';').first.toUpperCase();
        var value = line.substring(separator + 1);
        final zone = RegExp(
          r'TZID="?([^";]+)',
          caseSensitive: false,
        ).firstMatch(rawKey)?.group(1);
        if (zone != null &&
            (key == 'DTSTART' || key == 'DTEND') &&
            !value.endsWith('Z') &&
            value.contains('T')) {
          try {
            final wall = _parseDate('${value}Z')!;
            value = _formatUtc(
              tz.TZDateTime(
                tz.getLocation(zone),
                wall.year,
                wall.month,
                wall.day,
                wall.hour,
                wall.minute,
                wall.second,
              ),
            );
          } catch (_) {
            warnings?.add('Zona $zone desconocida. Se usará la hora local.');
          }
        }
        current[key] = value;
      }
    }
    return tasks;
  }

  static Task? _taskFromEvent(Map<String, String> event) {
    final start = _parseDate(event['DTSTART']);
    if (start == null) return null;
    var end = _parseDate(event['DTEND']);
    end ??= event['DTSTART']!.contains('T')
        ? start.add(const Duration(hours: 1))
        : start.add(const Duration(days: 1) - const Duration(seconds: 1));
    final title = _unescape(event['SUMMARY'] ?? '').trim();
    return Task(
      recurrence: event['RRULE']?.split('=').last.toLowerCase() ?? '',
      title: title.isEmpty ? 'Evento importado' : title,
      site: _emptyToNull(_unescape(event['LOCATION'] ?? '')),
      notes: _emptyToNull(_unescape(event['DESCRIPTION'] ?? '')),
      startTimeMilliseconds: start.millisecondsSinceEpoch,
      endTimeMilliseconds: end.millisecondsSinceEpoch,
    );
  }

  static String? _emptyToNull(String value) =>
      value.trim().isEmpty ? null : value.trim();

  static List<String> _unfold(String content) {
    final rawLines = content.split(RegExp(r'\r?\n'));
    final lines = <String>[];
    for (final raw in rawLines) {
      if ((raw.startsWith(' ') || raw.startsWith('\t')) && lines.isNotEmpty) {
        lines[lines.length - 1] = '${lines.last}${raw.substring(1)}';
      } else if (raw.trim().isNotEmpty) {
        lines.add(raw.trim());
      }
    }
    return lines;
  }

  static DateTime? _parseDate(String? value) {
    if (value == null) return null;
    final text = value.trim();
    final isUtc = text.endsWith('Z');
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 8) return null;
    int part(int start, int length) =>
        int.parse(digits.substring(start, start + length));
    final year = part(0, 4);
    final month = part(4, 2);
    final day = part(6, 2);
    var hour = 0;
    var minute = 0;
    var second = 0;
    if (digits.length >= 14) {
      hour = part(8, 2);
      minute = part(10, 2);
      second = part(12, 2);
    }
    if (isUtc) {
      return DateTime.utc(year, month, day, hour, minute, second);
    }

    return DateTime(year, month, day, hour, minute, second);
  }

  static String _formatUtc(DateTime date) {
    final utc = date.toUtc();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${utc.year.toString().padLeft(4, '0')}${two(utc.month)}${two(utc.day)}'
        'T${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
  }

  static String _escape(String value) => value
      .replaceAll('\\', '\\\\')
      .replaceAll('\n', '\\n')
      .replaceAll(',', '\\,')
      .replaceAll(';', '\\;');

  static String _unescape(String value) {
    final buffer = StringBuffer();
    var i = 0;
    while (i < value.length) {
      if (value[i] == '\\' && i + 1 < value.length) {
        final next = value[i + 1];
        buffer.write(next == 'n' || next == 'N' ? '\n' : next);
        i += 2;
      } else {
        buffer.write(value[i]);
        i++;
      }
    }
    return buffer.toString();
  }
}
