import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_native.dart' if (dart.library.js_interop) 'auth_web.dart';
import 'calendar_file.dart';

const googleClient = String.fromEnvironment(
  'GOOGLE_CALENDAR_CLIENT',
  defaultValue: '574148281822-540i25l9ldj0np731htha7qg8inbue9j.apps.googleusercontent.com',
);
const scope = 'https://www.googleapis.com/auth/calendar';

class GoogleAgenda {
  final http.Client client;
  final String token;
  GoogleAgenda(this.token, {http.Client? transport})
    : client = transport ?? http.Client();
  static Future<void> prepare() => prepareGoogle(googleClient);
  static Future<GoogleAgenda> connect({bool edit = false}) async =>
      GoogleAgenda(
        await googleAccess(
          googleClient,
          edit
              ? ['$scope.events']
              : ['$scope.calendarlist.readonly', '$scope.events.readonly'],
        ),
      );
  Future<Row> send(
    List<String> path,
    Map<String, String> params, {
    String? etag,
    Row? patch,
  }) async {
    final uri = Uri(
      scheme: 'https',
      host: 'www.googleapis.com',
      pathSegments: ['calendar', 'v3', ...path],
      queryParameters: params,
    );
    final req = http.Request(patch == null ? 'GET' : 'PATCH', uri)
      ..followRedirects = false;
    req.headers['Authorization'] = 'Bearer $token';
    if (patch != null) {
      if (etag == null || etag.isEmpty) {
        throw const FormatException(
          'Vuelve a leer el evento antes de editarlo.',
        );
      }
      req.headers['If-Match'] = etag;
      req.headers['Content-Type'] = 'application/json; charset=utf-8';
      req.body = jsonEncode(patch);
    }
    final res = await client.send(req).timeout(const Duration(seconds: 30));
    if (res.statusCode == 412) {
      throw const FormatException(
        'Google cambió esta cita. No se sobrescribió.',
      );
    }
    if (res.statusCode != 200) {
      await res.stream.drain<void>();
      throw FormatException(
        'Google Calendar (${res.statusCode}). Revisa la cuenta, los permisos y la activación de la API.',
      );
    }
    return jsonDecode(
      await res.stream.bytesToString().timeout(const Duration(seconds: 30)),
    ) as Row;
  }

  Future<List<Row>> pages(List<String> path, Map<String, String> params) async {
    final out = <Row>[];
    String? next;
    final visited = <String>{};
    do {
      final page = await send(path, {...params, 'pageToken': ?next});
      for (final row in (page['items'] as List? ?? []).cast<Row>()) {
        if (row['status'] == 'cancelled' || row['deleted'] == true) continue;
        if (row['reminders']?['useDefault'] == true) {
          row['reminders'] = {'overrides': page['defaultReminders']};
        }
        out.add(row);
      }
      next = page['nextPageToken'];
      if (out.length > 15000 ||
          next != null && (!visited.add(next) || visited.length > 200)) {
        throw const FormatException('Acota el rango de fechas.');
      }
    } while (next != null);
    return out;
  }

  Future<List<Row>> calendars() =>
      pages(['users', 'me', 'calendarList'], {'minAccessRole': 'reader'});
  Future<List<Appointment>> events(
    String calendar,
    DateTime from,
    DateTime until,
  ) async {
    final list = await pages(
      ['calendars', calendar, 'events'],
      {
        'timeMin': from.toUtc().toIso8601String(),
        'timeMax': until.toUtc().toIso8601String(),
        'singleEvents': 'true',
        'maxResults': '500',
        'orderBy': 'startTime',
      },
    );
    DateTime date(Row value) =>
        DateTime.parse(value['dateTime'] ?? value['date']).toLocal();
    return [
      for (final r in list)
        if (r['start'] != null && r['end'] != null)
          Appointment(
            calendar,
            r['id'],
            r['summary'] ?? 'Evento importado',
            date(r['start']),
            date(r['end']),
            allDay: r['start']['date'] != null,
            place: r['location'] ?? '',
            body: [
              r['description'],
              r['hangoutLink'],
              if (r['colorId'] != null) 'Color Google ${r["colorId"]}',
            ].whereType<String>().join('\n'),
            minutes: ((r['reminders']?['overrides'] as List?) ?? [])
                .where((v) => v['method'] == 'popup')
                .firstOrNull?['minutes'],
            googleId: r['id'],
            etag: r['etag'],
          ),
    ];
  }

  Future<Row> publish(Appointment e, Row local) async {
    if (e.googleId == null || e.allDay) {
      throw const FormatException(
        'Solo se pueden enviar cambios de citas con hora vinculadas a Google.',
      );
    }
    String iso(String field) => DateTime.fromMillisecondsSinceEpoch(
      local[field],
      isUtc: true,
    ).toIso8601String();
    final patch = <String, dynamic>{
      if (local['title'] != e.title) 'summary': local['title'],
      if (local['site'] != e.place) 'location': local['site'] ?? '',
      if (local['startTimeMilliseconds'] != e.start.millisecondsSinceEpoch)
        'start': {'dateTime': iso('startTimeMilliseconds')},
      if (local['endTimeMilliseconds'] != e.end.millisecondsSinceEpoch)
        'end': {'dateTime': iso('endTimeMilliseconds')},
    };
    if (patch.isEmpty) {
      throw const FormatException(
        'No hay cambios de título, lugar ni horario que enviar.',
      );
    }
    return send(
      ['calendars', e.source, 'events', e.googleId!],
      {},
      etag: e.etag,
      patch: patch,
    );
  }
}
