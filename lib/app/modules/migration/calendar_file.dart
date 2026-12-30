import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:rrule/rrule.dart';
import 'package:timezone/timezone.dart' as tz;

import '../notas/services/calendar_time_zones.dart';

typedef Row = Map<String, dynamic>;
String digest(Object? data) =>
    sha256.convert(utf8.encode(jsonEncode(data))).toString();
String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);

class Appointment {
  final String source, uid, title, body, place;
  final DateTime start, end;
  final bool allDay;
  final int? minutes;
  final String? googleId, etag;
  Appointment(
    this.source,
    this.uid,
    this.title,
    this.start,
    this.end, {
    this.body = '',
    this.place = '',
    this.minutes,
    this.allDay = false,
    this.googleId,
    this.etag,
  });
  String get key => digest([source, uid]);
}

String unescape(String s) => s.replaceAllMapped(
  RegExp(r'\\(.)'),
  (m) => m[1]!.toLowerCase() == 'n' ? '\n' : m[1]!,
);
Duration? duration(String s) {
  final m = RegExp(
    r'^(-?)P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
  ).firstMatch(s);
  if (m == null) return null;
  int n(int i) => int.tryParse(m[i] ?? '') ?? 0;
  return Duration(
        days: n(2) * 7 + n(3),
        hours: n(4),
        minutes: n(5),
        seconds: n(6),
      ) *
      (m[1] == '-' ? -1 : 1);
}

class Fields {
  final fields = <String, List<String>>{};
  final zones = <String, String>{};
  Fields(String text) {
    var alarm = false;
    for (final line in text.split('\n')) {
      if (line == 'BEGIN:VALARM') alarm = true;
      if (line == 'END:VALARM') alarm = false;
      final split = line.indexOf(':');
      if (split < 1) continue;
      final head = line.substring(0, split),
          k = head.split(';').first.toUpperCase();
      if (alarm && k != 'TRIGGER') continue;
      (fields[k] ??= []).add(line.substring(split + 1));
      final z = RegExp(r'TZID="?([^";]+)').firstMatch(head);
      if (z != null) zones[k] = z[1]!;
    }
  }
  String value(String k) => fields[k]?.firstOrNull ?? '';
  DateTime? date(String k) => value(k).isEmpty ? null : convert(k, value(k));
  Iterable<DateTime> dates(String k) =>
      fields[k]?.expand((s) => s.split(',')).map((s) => convert(k, s)) ??
      <DateTime>[];
  DateTime convert(String k, String s) {
    final utc = s.endsWith('Z');
    if (!RegExp(r'^\d{8}(T\d{6}Z?)?$').hasMatch(s)) {
      throw const FormatException();
    }
    final d = DateTime.parse(
      s.length == 8
          ? '${s}T000000Z'
          : utc
          ? s
          : '${s}Z',
    );
    if (dayKey(d).replaceAll('-', '') != s.substring(0, 8) ||
        s.length > 8 &&
            (int.parse(s.substring(9, 11)) > 23 ||
                int.parse(s.substring(11, 13)) > 59 ||
                int.parse(s.substring(13, 15)) > 59)) {
      throw const FormatException();
    }
    return utc ? d.toLocal() : local(k, d, wall: true);
  }

  DateTime local(String k, DateTime d, {bool wall = false}) {
    if (!wall && value(k).endsWith('Z')) return d.toLocal();
    final zone = zones[k];
    if (zone == null) {
      return DateTime(d.year, d.month, d.day, d.hour, d.minute, d.second);
    }
    return DateTime.fromMillisecondsSinceEpoch(
      tz.TZDateTime(
        tz.getLocation(zone),
        d.year,
        d.month,
        d.day,
        d.hour,
        d.minute,
        d.second,
      ).millisecondsSinceEpoch,
    );
  }
}

class CalendarFile {
  final DateTime from, until;
  final events = <Appointment>[];
  final issues = <String>[];
  final _origins = <String>{};
  CalendarFile(this.from, this.until);
  void read(Uint8List bytes) {
    if (bytes.length > 20000000) throw const FormatException('Máximo 20 MB.');
    if (bytes.length > 3 && bytes[0] == 80 && bytes[1] == 75) {
      final archive = ZipDecoder().decodeBytes(bytes);
      var total = 0;
      if (archive.length > 200) {
        throw const FormatException('Demasiados archivos.');
      }
      for (final file in archive) {
        if (!file.isFile ||
            !file.name.toLowerCase().endsWith('.ics') ||
            file.name.startsWith('__MACOSX/')) {
          continue;
        }
        total += file.size;
        if (total > 32000000 || file.size < 0) {
          throw const FormatException('ZIP demasiado grande.');
        }
        final content = file.content;
        if (content.length != file.size || getCrc32(content) != file.crc32) {
          throw const FormatException('ZIP dañado.');
        }
        parse(utf8.decode(content), file.name.split('/').last);
      }
    } else {
      parse(utf8.decode(bytes), 'Calendario');
    }
  }

  void parse(String input, String fallback) {
    CalendarTimeZones.ensureInitialized();
    final text = input
        .replaceAll(RegExp(r'\r?\n[ \t]'), '')
        .replaceAll('\r', '');
    var source = unescape(
      RegExp(r'^X-WR-CALNAME:(.+)$', multiLine: true).firstMatch(text)?[1] ??
          fallback,
    );
    if (!_origins.add(source)) {
      final stem = source;
      int i = 2;
      do {
        source = '$stem ($i)';
        i++;
      } while (!_origins.add(source));
    }
    final blocks = RegExp(
      r'^BEGIN:VEVENT\n(.*?)^END:VEVENT',
      multiLine: true,
      dotAll: true,
    ).allMatches(text).map((m) => Fields(m[1]!)).toList();
    if (blocks.isEmpty) issues.add('$source · Sin eventos.');
    final excluded = <String>{};
    for (final e in blocks) {
      try {
        final id = e.date('RECURRENCE-ID');
        if (id != null) {
          excluded.add('${e.value("UID")}/${id.millisecondsSinceEpoch}');
        }
      } catch (_) {
        issues.add('Excepción sin fecha válida.');
      }
    }
    for (final e in blocks) {
      if (e.value('STATUS') == 'CANCELLED') continue;
      final name = unescape(e.value('SUMMARY'));
      try {
        final start = e.date('DTSTART')!;
        final all = e.value('DTSTART').length == 8;
        final length = duration(e.value('DURATION'));
        final end =
            e.date('DTEND') ??
            (all
                ? DateTime(
                    start.year,
                    start.month,
                    start.day + (length?.inDays ?? 1),
                  )
                : start.add(length ?? Duration.zero));
        if (end.isBefore(start)) throw const FormatException();
        final uid = e.value('UID').isEmpty
            ? digest([name, start.millisecondsSinceEpoch])
            : e.value('UID');
        final rule = e.value('RRULE');
        final exceptions = e
            .dates('EXDATE')
            .map((d) => d.millisecondsSinceEpoch)
            .toSet();
        final times = <int, DateTime>{};
        void include(DateTime d) {
          if (!d.isBefore(from) && d.isBefore(until)) {
            times[d.millisecondsSinceEpoch] = d;
          }
          if (times.length + events.length > 15000) {
            throw const FormatException(
              'Más de 15.000 citas. Acota el periodo.',
            );
          }
        }

        include(start);
        e.dates('RDATE').forEach(include);
        if (rule.isNotEmpty) {
          if (start.year < 1800 ||
              rule.length > 1024 ||
              rule.contains(RegExp(r'INTERVAL=0+($|;)'))) {
            throw const FormatException();
          }
          if (!RegExp(r'^FREQ=(DAILY|WEEKLY|MONTHLY|YEARLY)(;|$)')
                  .hasMatch(rule) ||
              rule.contains(
                RegExp(r'BY(HOUR|MINUTE|SECOND)=|INTERVAL=0(;|$)'),
              )) {
            throw const FormatException();
          }
          final wall = all
              ? DateTime.utc(start.year, start.month, start.day)
              : DateTime.parse(
                  '${e.value('DTSTART').replaceFirst(RegExp(r'Z$'), '')}Z',
                );
          final untilMatch = RegExp(r'UNTIL=([0-9T]+Z?)').firstMatch(rule);
          final last = untilMatch == null
              ? null
              : e.convert('DTSTART', untilMatch[1]!);
          final rr = RecurrenceRule.fromString(
            'RRULE:${rule.replaceFirst(RegExp(r';UNTIL=[0-9TZ]+'), '')}',
          );
          for (final tick in rr.getInstances(
            start: wall,
            before: DateTime.utc(until.year, until.month, until.day + 2),
          )) {
            final date = e.local('DTSTART', tick);
            if (last != null && date.isAfter(last)) break;
            include(date);
          }
        }
        final original = e.date('RECURRENCE-ID');
        final trigger = duration(e.value('TRIGGER'));
        if (e.value('TRIGGER').isNotEmpty &&
            (trigger == null ||
                !trigger.isNegative ||
                (e.fields['TRIGGER']?.length ?? 0) > 1)) {
          issues.add(
            '$name · Revisa los avisos. Solo se conserva el primero relativo al inicio.',
          );
        }
        final info = [
          unescape(e.value('DESCRIPTION')),
          e.value('URL'),
          e.value('X-GOOGLE-CONFERENCE'),
          e.value('COLOR'),
        ].where((s) => s.isNotEmpty).join('\n');
        for (final item in times.entries) {
          if (exceptions.contains(item.key) ||
              original == null && excluded.contains('$uid/${item.key}')) {
            continue;
          }
          final d = item.value;
          final finish = all
              ? DateTime(
                  d.year,
                  d.month,
                  d.day +
                      DateTime.utc(end.year, end.month, end.day)
                          .difference(
                            DateTime.utc(start.year, start.month, start.day),
                          )
                          .inDays,
                )
              : d.add(end.difference(start));
          final suffix =
              original?.millisecondsSinceEpoch ??
              (rule.isNotEmpty || e.value('RDATE').isNotEmpty
                  ? item.key
                  : null);
          events.add(
            Appointment(
              source,
              suffix == null ? uid : '$uid/$suffix',
              name.isEmpty ? 'Evento importado' : name,
              d,
              finish,
              body: info,
              place: unescape(e.value('LOCATION')),
              allDay: all,
              minutes: trigger?.isNegative == true
                  ? trigger?.inMinutes.abs()
                  : null,
            ),
          );
        }
      } catch (error) {
        if (error is FormatException && error.message.contains('15.000')) {
          rethrow;
        }
        issues.add(
          '$name · Fecha, zona o repetición no compatible. No se importó.',
        );
      }
    }
  }
}
