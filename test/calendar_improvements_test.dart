import 'dart:convert';

import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/data/model/shared_shift_type.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/table_calendar.dart';
import 'package:calendario2/app/modules/sync/services/spaces.dart';
import 'package:calendario2/app/modules/sync/providers/auth_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Permisos independientes y compatibilidad con editores previos', () {
    for (final bit in [1, 2, 4]) {
      expect(spaceAllows({'level': 1, 'mask': 7}, bit), isFalse);
      expect(spaceAllows({'level': 2}, bit), isTrue);
      for (final mask in [1, 2, 4]) {
        expect(spaceAllows({'level': 2, 'mask': mask}, bit), bit == mask);
      }
    }
  });
  test('Cambios parciales respetan calendario, revisión, traslado y baja', () {
    final row = {
      'calendar_id': 'a',
      'sync_key': 'k',
      'shift_date': '2027-01-03',
      'revision': 2,
    };
    final other = {...row, 'calendar_id': 'b'};
    for (final delta in [
      {'is_deleted': true},
      {'shift_date': '2027-02-01'},
    ]) {
      expect(
        mergeChanges(
          [row, other],
          [
            {...row, ...delta, 'revision': 3},
            {...other, 'revision': 1, 'is_deleted': true},
          ],
          '2027-01-01',
          '2027-02-01',
        ),
        [other],
      );
    }
  });
  test(
    'El vínculo respeta cambios de terceros aunque el original siga igual',
    () {
      final d = CuadranteDay(
        dateTime: DateTime(2027),
        syncKey: 'k',
        title: 'M',
      );
      final r = {...linkFields(d), 'sync_key': 'copy/u/k', 'revision': 1};
      final base = planLink('u', 'a', [d], [r], {});
      final prior = {'revisions': base.revisions, 'hashes': base.hashes};
      expect(base.writes, isEmpty);
      final conflict = planLink(
        'u',
        'a',
        [d],
        [
          {...r, 'revision': 2, 'title': 'N'},
        ],
        prior,
      );
      expect(conflict.writes, isEmpty);
      expect(conflict.differences.single, contains('Revisar'));
      d.title = 'T';
      expect(
        planLink(
          'u',
          'a',
          [d],
          [r],
          prior,
        ).writes.single['p_expected_revision'],
        1,
      );
    },
  );
  test('Caché opcional aislada y pendientes independientes', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final a = SpaceStore('a', prefs), b = SpaceStore('b', prefs);
    expect(a.offlineList(), isNull);
    await prefs.setBool('${a.prefix}offline', true);
    await a.remember([
      {'id': 'c', 'level': 2},
    ]);
    expect(a.offlineList(), isNotNull);
    await a.enqueue('save', {'p_calendar_id': 'c'});
    expect(b.pending, isEmpty);
    await a.clearCache();
    expect(a.offlineList(), isNull);
    expect(a.pending, hasLength(1));
  });
  test(
    'Los turnos compartidos conservan cada color, descripción y horario',
    () {
      final calendar = {
        'id': 'trabajo',
        'name': 'Trabajo',
        'color': '#FF9800',
        'level': 1,
      };
      CloudEvent event(String day, String? color) => CloudEvent(calendar, {
        'shift_date': day,
        'title': 'N',
        'color': color,
        'start_hour': '22:00',
        'end_hour': '07:00',
        'description': 'Noche',
      }, false);
      final days = mergeCalendarDays({}, [
        event('2027-01-03', '#246AB1'),
        event('2027-01-04', 'ff208043'),
        event('2027-01-05', 'invalid'),
      ], null);
      expect(days.values.map((list) => list.single.color), [
        'ff246ab1',
        'ff208043',
        'ffff9800',
      ]);
      final night = days.values.first.single;
      expect(night.startHour, '22:00');
      expect(night.endHour, '07:00');
      expect(night.description, 'Noche');
      expect(
        CloudEvent(calendar, {'color': '#112233'}, true).displayHex,
        'ffff9800',
      );
      expect(shiftHex('0xFF124ABC'), 'ff124abc');
      expect(shiftHex(''), isNull);
      expect(receivedType({'is_deleted': true, 'title': 'M'}, null), isNull);
    },
  );
  test('La paleta local anterior no sustituye al remitente y la edición posterior es personal', () {
    final row = {'title': 'M', 'color': '#663399'};
    final type = receivedType(row, null)!
      ..id = 7
      ..color = 'ff202020';
    final e = CloudEvent(
      {'color': '#ff9800'},
      row,
      false,
      binding: (id: 7, original: 'ff202020'),
    );
    expect(e.withLocalType(type).displayHex, 'ff663399');
    type.color = '#43bf17';
    expect(e.withLocalType(type).displayHex, 'ff43bf17');
    expect(e.row['color'], '#663399');
    expect(e.displayHex, 'ff663399');
  });
  test(
    'sin conexión mantiene el filtro sin conceder acceso a espacios',
    () async {
      SharedPreferences.setMockInitialValues({
        'hidden_spaces_u': <String>['c'],
        'calendar_cached_uid': 'u',
        'supabase_shared_calendar_id': 'c',
        'supabase_shared_calendar_name': 'Casa',
        'shared_notes_u_c': <String>['x'],
      });
      final prefs = await SharedPreferences.getInstance();
      Spaces.visibilityStore = prefs;
      addTearDown(() => Spaces.visibilityStore = null);
      final c = ProviderContainer(
        overrides: [
          authUserProvider.overrideWith(
            (ref) => Stream.value(
              const User(
                id: 'u',
                appMetadata: {},
                userMetadata: {},
                aud: 'authenticated',
                createdAt: '2026-01-01',
              ),
            ),
          ),
          spacesProvider.overrideWith(
            (ref) async => throw StateError('offline'),
          ),
        ],
      );
      addTearDown(c.dispose);
      final sub = c.listen(localVisibilityProvider, (_, _) {});
      addTearDown(sub.close);
      await c.read(authUserProvider.future);
      await expectLater(c.read(spacesProvider.future), throwsStateError);
      final day = DateTime(2026, 1, 1);
      final local = {
        day: [
          CuadranteDay(cuadranteName: 'Casa'),
          CuadranteDay(cuadranteName: 'Personal'),
        ],
      };
      final mask = c.read(localVisibilityProvider)!;
      c.read(widgetVisibilityProvider);
      await Future<void>.delayed(Duration.zero);
      expect(jsonDecode(prefs.getString('widget_visibility')!), {
        'hidden': 'Casa',
        'linked': ['x'],
      });
      expect(c.read(activeSpacesProvider), isNull);
      expect(
        mergeCalendarDays(
          local,
          [],
          mask.hiddenLegacy,
        )[day]!.single.cuadranteName,
        'Personal',
      );
      expect(mask.showNote('x', 0), isFalse);
      expect(mask.showNote('y', 0), isTrue);
      expect(Spaces.offlineMask(prefs, 'v'), isNull);
      expect(local[day], hasLength(2));
    },
  );
  test('la nota compartida mantiene identidad y no ocupa un turno', () {
    final note = CloudEvent(
      {'name': 'Casa', 'color': '#ffffff'},
      {'title': 'Cita', 'sync_key': 'n1', 'note_date': '2026-01-01'},
      true,
    );
    final turn = CloudEvent(note.calendar, {
      'title': 'T',
      'shift_date': '2026-01-01',
    }, false);
    expect(
      mergeCalendarDays({}, [note, turn], null).values.single.single.title,
      'T',
    );
    expect(
      mergeCalendarNotes({}, [note, turn]).values.single.single.syncKey,
      'n1',
    );
  });
  test(
    'Catálogo paginado de invitado sin turnos ocultos, propios ni notas',
    () async {
      final spaces = Spaces(
        'invitado',
        {
          'calendars': [
            {'id': 'c', 'level': 1, 'color': '#ff9800'},
            {'id': 'p', 'level': 3},
            {'id': 'h', 'level': 1},
          ],
        },
        {'h'},
      );
      var calls = 0;
      final client = SupabaseClient(
        'https://example.invalid',
        'fake',
        httpClient: MockClient((request) async {
          final q = request.url.queryParameters;
          expect(q['calendar_id'], 'eq.c');
          expect(q['is_deleted'], 'eq.false');
          expect(q['select'], isNot(contains('shift_date')));
          expect(q['sync_key'], [null, 'gt.a', 'gt.b'][calls]);
          final page = calls++ == 0
              ? [
                  {'sync_key': 'a', 'title': 'M', 'color': '#123456'},
                ]
              : calls == 2
              ? [
                  {'sync_key': 'b', 'title': 'N', 'color': 'ff004422'},
                ]
              : [];
          return http.Response(
            jsonEncode(page),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      addTearDown(client.dispose);
      for (final id in ['p', 'h', 'x']) {
        expect(
          await spaces.invitedTypes(id, active: () => true, connection: client),
          isEmpty,
        );
      }
      final result = await spaces.invitedTypes(
        'c',
        active: () => true,
        connection: client,
      );
      expect(result.values.map((t) => t.color), ['ff123456', 'ff004422']);
      expect(calls, 3);
    },
  );
  for (final size in [1, 3, 10]) {
    test('lectura completa de $size calendarios con dos consultas', () async {
      var calls = 0;
      final ids = List.generate(size, (i) => 'id$i');
      final client = SupabaseClient(
        'https://example.invalid',
        'fake',
        httpClient: MockClient((request) async {
          calls++;
          final filter = request.url.queryParameters['calendar_id']!;
          for (final id in ids) {
            expect(filter, contains(id));
          }
          expect(filter, isNot(contains('hidden')));
          return http.Response(
            '[]',
            200,
            request: request,
            headers: {
              'content-type': 'application/json',
              'content-range': '*/0',
            },
          );
        }),
      );
      addTearDown(client.dispose);
      final s = Spaces(
        'u',
        {
          'calendars': [
            for (final id in [...ids, 'hidden']) {'id': id},
          ],
        },
        {'hidden'},
      );
      expect(await s.month(DateTime(2026), connection: client), isEmpty);
      expect(calls, 2);
    });
  }
  test(
    'paginación con límite bajo y claves iguales en distintos calendarios',
    () async {
      final client = SupabaseClient(
        'https://example.invalid',
        'fake',
        httpClient: MockClient((request) async {
          final q = request.url.queryParameters;
          final data = [
            if (request.url.path.endsWith('shifts'))
              for (final id in ['a', 'b', 'c'])
                for (final k in ['01', '02', '03'])
                  if (q['calendar_id']!.contains(id) &&
                      k.compareTo(q['sync_key']?.substring(3) ?? '') > 0)
                    {
                      'calendar_id': id,
                      'sync_key': k,
                      'shift_date': '2026-01-01',
                    },
          ];
          final page = data.take(2).toList();
          return http.Response(
            jsonEncode(page),
            200,
            request: request,
            headers: {
              'content-type': 'application/json',
              'content-range': data.isEmpty
                  ? '*/0'
                  : '0-${page.length - 1}/${data.length}',
            },
          );
        }),
      );
      addTearDown(client.dispose);
      final s = Spaces('u', {
        'calendars': [
          for (final id in ['c', 'a', 'b']) {'id': id},
        ],
      }, {});
      final events = await s.month(DateTime(2026), connection: client);
      expect(events, hasLength(9));
      expect(
        events.map((e) => (e.calendar['id'], e.row['sync_key'])).toSet(),
        hasLength(9),
      );
    },
  );
}
