import 'dart:convert';

import 'package:calendario2/app/data/model/cuadrante_day.dart';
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
