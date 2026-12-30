import 'package:material_ui/material_ui.dart' hide Row;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calendario2/app/modules/migration/wizard.dart';
import 'package:calendario2/app/modules/sync/services/spaces.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:calendario2/app/modules/migration/calendar_file.dart';
import 'package:calendario2/app/modules/migration/google_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;

void main() {
  testWidgets('asistente en móvil estrecho sin cuenta', (tester) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [activeSpacesProvider.overrideWithValue(null)],
        child: const MaterialApp(home: MigrationWizard()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Abrir ICS o ZIP de Google'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('Historial y deshacer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  CalendarFile make() => CalendarFile(DateTime(2027), DateTime(2028));
  test('ZIP con dos calendarios, segundo martes y excepción', () {
    final data = Archive();
    for (final name in ['Casa', 'Trabajo']) {
      data.addFile(
        ArchiveFile.string('$name.ics', '''BEGIN:VCALENDAR
X-WR-CALNAME:$name
BEGIN:VEVENT
UID:event
DTSTART;VALUE=DATE:20270112
DTEND;VALUE=DATE:20270113
RRULE:FREQ=MONTHLY;COUNT=4;BYDAY=2TU
EXDATE;VALUE=DATE:20270209
SUMMARY:Fiesta
END:VEVENT
END:VCALENDAR'''),
      );
    }
    final file = make()..read(Uint8List.fromList(ZipEncoder().encode(data)));
    expect(file.issues, isEmpty);
    expect(file.events.length, 6);
    expect(file.events.first.allDay, true);
    expect(file.events[1].start, DateTime(2027, 3, 9));
    expect(file.events.last.source, 'Trabajo');
  });
  test('Madrid, alarma, cambio de hora, cancelación y cambio de día', () {
    final f = make()
      ..parse('''BEGIN:VEVENT
UID:t
SUMMARY:Turno
DTSTART;TZID=Europe/Madrid:20270327T080000
DTEND;TZID=Europe/Madrid:20270327T160000
RRULE:FREQ=DAILY;UNTIL=20270330T090000Z
RDATE;TZID=Europe/Madrid:20270410T080000
BEGIN:VALARM
TRIGGER:-PT15M
DESCRIPTION:Aviso
END:VALARM
END:VEVENT
BEGIN:VEVENT
UID:t
STATUS:CANCELLED
RECURRENCE-ID;TZID=Europe/Madrid:20270329T080000
END:VEVENT
BEGIN:VEVENT
UID:t
RECURRENCE-ID;TZID=Europe/Madrid:20270330T080000
DTSTART;TZID=Europe/Madrid:20270401T080000
SUMMARY:Cambio
END:VEVENT''', 'A');
    expect(f.issues, isEmpty);
    expect(f.events.length, 4);
    expect(f.events.first.start.toUtc(), DateTime.utc(2027, 3, 27, 7));
    expect(f.events.first.minutes, 15);
    expect(f.events.first.body, '');
    expect(
      f.events.any((e) => e.start.toUtc() == DateTime.utc(2027, 3, 28, 6)),
      isTrue,
    );
    expect(f.events.last.title, 'Cambio');
  });
  test('fecha inválida se comunica', () {
    final f = make()
      ..parse('BEGIN:VEVENT\nDTSTART:20270230T100000\nEND:VEVENT', 'A');
    expect(f.issues, hasLength(1));
    expect(f.events, isEmpty);
  });
  test('paginación, cambio local y rechazo por revisión remota', () async {
    final api = GoogleAgenda(
      'mock',
      transport: MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer mock');
        if (req.method == 'PATCH') {
          expect(req.headers['If-Match'], 'v1');
          expect(jsonDecode(req.body), {'summary': 'Nueva'});
          return http.Response('', 412);
        }
        if (req.url.queryParameters['pageToken'] == null) {
          return http.Response('{"nextPageToken":"p"}', 200);
        }
        return http.Response(
          '{"items":[{"id":"id","etag":"v1","summary":"A","start":{"dateTime":"2027-01-03T08:00:00Z"},"end":{"dateTime":"2027-01-03T09:00:00Z"}}]}',
          200,
        );
      }),
    );
    final e = (await api.events(
      'a@google.com',
      DateTime(2027),
      DateTime(2028),
    )).single;
    await expectLater(
      api.publish(e, {
        'title': 'Nueva',
        'site': '',
        'startTimeMilliseconds': e.start.millisecondsSinceEpoch,
        'endTimeMilliseconds': e.end.millisecondsSinceEpoch,
      }),
      throwsFormatException,
    );
  });
  test('5000 citas y repetición ilimitada con límite de fechas', () {
    final f = make()
      ..parse(
        List.generate(
          5000,
          (i) =>
              'BEGIN:VEVENT\nUID:$i\nDTSTART:20270101T120000\nSUMMARY:Cita $i\nEND:VEVENT',
        ).join('\n'),
        'A',
      );
    expect(f.events.length, 5000);
    final daily = make()
      ..parse(
        'BEGIN:VEVENT\nDTSTART:20270101T120000\nRRULE:FREQ=DAILY\nEND:VEVENT',
        'A',
      );
    expect(daily.events.length, 365);
  });
}
