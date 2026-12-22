import '../../../data/model/taskModel.dart';

/// Importación/exportación iCalendar (.ics) de notas/eventos.
///
/// Cada VEVENT importado se convierte en una nota (título, ubicación,
/// descripción y fechas). Las recurrencias (RRULE) no se expanden en esta
/// versión: se importa la primera ocurrencia tal cual.
abstract class IcsService {
  static String exportTasks(List<Task> tasks) {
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
        'SUMMARY:${_escape(task.title?.trim().isNotEmpty == true ? task.title! : 'Nota')}',
        if ((task.notes ?? '').trim().isNotEmpty)
          'DESCRIPTION:${_escape(task.notes!.trim())}',
        if ((task.site ?? '').trim().isNotEmpty)
          'LOCATION:${_escape(task.site!.trim())}',
        'END:VEVENT',
      ]);
    }
    lines.add('END:VCALENDAR');
    return '${lines.join('\r\n')}\r\n';
  }

  static List<Task> importTasks(String content) {
    final lines = _unfold(content);
    final tasks = <Task>[];
    Map<String, String>? current;
    for (final line in lines) {
      if (line == 'BEGIN:VEVENT') {
        current = {};
      } else if (line == 'END:VEVENT') {
        final event = current;
        current = null;
        if (event == null) continue;
        final task = _taskFromEvent(event);
        if (task != null) tasks.add(task);
      } else if (current != null) {
        final separator = line.indexOf(':');
        if (separator <= 0) continue;
        final rawKey = line.substring(0, separator);
        final key = rawKey.split(';').first.toUpperCase();
        current[key] = line.substring(separator + 1);
      }
    }
    return tasks;
  }

  static Task? _taskFromEvent(Map<String, String> event) {
    final start = _parseDate(event['DTSTART']);
    if (start == null) return null;
    var end = _parseDate(event['DTEND']);
    if (end == null) {
      end = event['DTSTART']!.contains('T')
          ? start.add(const Duration(hours: 1))
          : start.add(const Duration(days: 1) - const Duration(seconds: 1));
    }
    final title = _unescape(event['SUMMARY'] ?? '').trim();
    return Task(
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
    // Con TZID se toma la hora local indicada (sin conversión por nombre de zona).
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
