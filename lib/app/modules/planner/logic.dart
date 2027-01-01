import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../data/model/cuadrante_day.dart';
import '../home/utils/shift_time_utils.dart';

typedef Json = Map<String, dynamic>;
String iso(DateTime d) => d.toIso8601String().substring(0, 10);
DateTime midnight(DateTime d) => DateTime(d.year, d.month, d.day);
String two(int n) => n.toString().padLeft(2, '0');
String hh(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
String label(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';
String fold(String value) {
  var s = value.trim().toLowerCase();
  const chars = 'áéíóúü';
  for (var i = 0; i < chars.length; i++) {
    s = s.replaceAll(chars[i], 'aeiouu'[i]);
  }
  return s;
}

class Entry {
  Entry(
    this.date,
    this.name,
    this.group, {
    this.detail = '',
    this.shift = false,
    this.start = '',
    this.end = '',
    this.key = '',
    this.recordId,
    this.reminder,
    this.done = false,
    this.holiday = false,
  });
  final String? recordId;
  final DateTime? reminder;
  final DateTime date;
  final String name, group, detail, start, end, key;
  final bool shift, done, holiday;
  bool get free =>
      fold('$name $detail').contains('libre') || fold(name) == 'vacaciones';
  int get minutes =>
      !shift || free ? 0 : ShiftTimeUtils.durationMinutes(start, end) ?? 0;
  bool get weekend => date.weekday >= 6;
  // Minutos de reloj. El intervalo de referencia es 22:00–06:00.
  int get nightMinutes {
    final time = begin;
    if (time == null || minutes <= 0) return 0;
    final a = time.hour * 60 + time.minute, b = a + minutes;
    int overlap(int lo, int hi) => (b.clamp(lo, hi) - a.clamp(lo, hi)).toInt();
    return overlap(0, 360) + overlap(1320, 1800) + overlap(2760, 2880);
  }

  bool matches(String query) => fold(query)
      .split(RegExp(r'\s+'))
      .every(fold('$name $group $detail ${label(date)} $start $end').contains);
  DateTime? at(String clock) {
    final p = clock.split(':');
    if (p.length != 2) return null;
    final h = int.tryParse(p.first), m = int.tryParse(p.last);
    if (h == null || m == null || h < 0 || m < 0 || h > 23 || m > 59) {
      return null;
    }
    return DateTime(date.year, date.month, date.day, h, m);
  }

  DateTime? get begin => at(start);
  DateTime? get finish {
    final b = begin, e = at(end);
    if (b == null || e == null) return null;
    return e.isBefore(b)
        ? DateTime(e.year, e.month, e.day + 1, e.hour, e.minute)
        : e;
  }

  bool busy(DateTime from, DateTime to) {
    if (free || done || holiday) return false;
    final a = begin ?? midnight(date), b = finish;
    final until = b != null && b.isAfter(a)
        ? b
        : DateTime(date.year, date.month, date.day + 1);
    return a.isBefore(to) && until.isAfter(from);
  }

  factory Entry.local(CuadranteDay t) => Entry(
    t.dateTime!,
    t.title ?? 'Turno',
    t.cuadranteName ?? 'Agenda',
    shift: true,
    detail: t.description ?? '',
    start: t.startHour ?? '',
    end: t.endHour ?? '',
    key: t.syncKey ?? '',
  );
}

List<DateTime> generateDates(
  DateTime first,
  DateTime last,
  String rule,
  Set<String> excluded,
) {
  if (last.isBefore(first) || last.difference(first).inDays > 730) {
    throw ArgumentError('Intervalo no válido');
  }
  final result = <DateTime>[];
  for (var i = 0; ; i++) {
    final d = DateTime(first.year, first.month, first.day + i);
    if (d.isAfter(last)) break;
    final match = switch (rule) {
      'laborables' => d.weekday <= 5,
      'primer lunes' => d.weekday == 1 && d.day <= 7,
      'último viernes' =>
        d.weekday == 5 && DateTime(d.year, d.month, d.day + 7).month != d.month,
      _ => i % (int.parse(rule)) == 0,
    };
    if (match && !excluded.contains(iso(d))) result.add(d);
  }
  return result;
}

List<CuadranteDay> parseRoster(String text, String group) {
  final rows = <CuadranteDay>[];
  final pattern = RegExp(
    r'^(\d{1,4})[./-](\d{1,2})[./-](\d{1,4})[\s;,]+(.+?)[\s;,]+(\d{1,2}:[0-5]\d)[\s;,–-]+(\d{1,2}:[0-5]\d)$',
  );
  final seen = <String>{};
  for (final line in const LineSplitter().convert(text)) {
    if (line.trim().isEmpty) continue;
    final m = pattern.firstMatch(line.trim());
    if (m == null) throw FormatException('Revisa la línea ${rows.length + 1}');
    final eu = m[3]!.length == 4;
    final y = int.parse(m[eu ? 3 : 1]!),
        month = int.parse(m[2]!),
        day = int.parse(m[eu ? 1 : 3]!);
    final date = DateTime(y, month, day);
    if (y < 2000 ||
        y > 2100 ||
        month != date.month ||
        day != date.day ||
        ShiftTimeUtils.durationMinutes(m[5], m[6]) == null) {
      throw FormatException(
        'Fecha u horario incorrectos en la línea ${rows.length + 1}',
      );
    }
    final start = m[5]!.padLeft(5, '0'), end = m[6]!.padLeft(5, '0');
    if (!seen.add('${iso(date)}$start$end')) {
      throw const FormatException('Hay filas repetidas');
    }
    rows.add(
      CuadranteDay(
        cuadranteName: group,
        dateTime: date,
        title: m[4]!.trim().split(' ').first,
        description: m[4]!.trim(),
        startHour: start,
        endHour: end,
        color: '#287C79',
      ),
    );
    if (rows.length > 750) throw const FormatException('Máximo de 750 turnos');
  }
  return rows;
}

class Vault {
  static Future<SecretKey> _key(String password, List<int> salt) => Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
  static Future<String> seal(String value, String password) async {
    if (password.length < 12) throw ArgumentError('Usa al menos 12 caracteres');
    final cipher = AesGcm.with256bits();
    final salt = await (await cipher.newSecretKey()).extractBytes();
    final box = await cipher.encrypt(
      utf8.encode(value),
      secretKey: await _key(password, salt),
    );
    return jsonEncode({
      'v': 1,
      'salt': base64Encode(salt),
      'data': base64Encode(box.concatenation()),
    });
  }

  static Future<String> open(String value, String password) async {
    final raw = jsonDecode(value) as Json;
    if (raw['v'] != 1) throw const FormatException();
    final box = SecretBox.fromConcatenation(
      Uint8List.fromList(base64Decode(raw['data'])),
      nonceLength: 12,
      macLength: 16,
    );
    return utf8.decode(
      await AesGcm.with256bits().decrypt(
        box,
        secretKey: await _key(password, base64Decode(raw['salt'])),
      ),
    );
  }
}

enum PlanAction { same, upload, download, conflict }

PlanAction planAction(
  String? baseline,
  String local,
  String remote, {
  required bool firstDevice,
}) {
  if (local == remote) return PlanAction.same;
  if (local == baseline || (baseline == null && firstDevice)) {
    return PlanAction.download;
  }
  if (remote == baseline) return PlanAction.upload;
  return PlanAction.conflict;
}

List<int> reminders(
  Iterable<Entry> items,
  DateTime now, {
  required bool summary,
}) {
  final times = <int>{};
  final end = now.add(const Duration(days: 7));
  void include(DateTime t) {
    if (t.hour >= 8 &&
        t.hour < 22 &&
        t.isAfter(now.add(const Duration(minutes: 1))) &&
        t.isBefore(end)) {
      times.add(t.millisecondsSinceEpoch);
    }
  }

  for (final e in items) {
    if (e.done || e.free) continue;
    if (e.holiday) {
      include(DateTime(e.date.year, e.date.month, e.date.day, 9));
    } else if (e.begin != null) {
      include(e.reminder ?? e.begin!.subtract(const Duration(minutes: 15)));
    }
  }
  if (summary) {
    for (var i = 0; i <= 7; i++) {
      include(DateTime(now.year, now.month, now.day + i, 8));
    }
  }
  return (times.toList()..sort()).take(64).toList();
}
