import 'package:calendario2/app/components/calendar_page.dart';
import 'package:crypto/crypto.dart';

import '../notas/services/android_calendar.dart';
import '../notas/services/notificaciones_service.dart';

import 'reader_stub.dart' if (dart.library.js_interop) 'reader_web.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/local/persistence_coordinator.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../../config/supabase_config.dart';
import '../../data/local/calendar_database.dart';
import '../../data/local/task_database.dart';
import '../../data/local/backup_service.dart';

import '../../data/model/task_model.dart';
import '../../data/model/cuadrante_day.dart';
import '../../data/platform_files.dart';
import '../home/providers/calendar_providers.dart';
import '../home/widgets/calendar/calendar_entry_sheet.dart';
import '../home/utils/shift_conflict_dialog.dart';
import '../notas/services/ics_service.dart';
import '../notas/services/recurrence_service.dart';
import '../festivos/services/festivos_service.dart';
import '../sync/services/spaces.dart';
import '../sync/services/sync_events.dart';

import '../sync/services/supabase_sync_service.dart';
import 'logic.dart';
part 'tools.dart';
part 'cloud.dart';
part 'work.dart';

typedef PlannerInput = ({
  String? payload,
  List<Task> notes,
  List<CuadranteDay> shifts,
});
final plannerSource = Provider<Future<PlannerInput> Function(String)>(
  (ref) => (user) async {
    final noteStore = NotasDB.instance;
    final encoded = await PersistenceCoordinator.run(() async {
      final db = await noteStore.db;
      await db.execute(
        'CREATE TABLE IF NOT EXISTS planner_local(owner TEXT PRIMARY KEY, payload TEXT NOT NULL)',
      );
      final data = await db.query(
        'planner_local',
        where: 'owner=?',
        whereArgs: [user],
      );
      return data.firstOrNull?['payload'] as String?;
    });
    return (
      payload: encoded,
      notes: await noteStore.getNotesFromDB(),
      shifts: await CalendarioDB.db.getCuadranteList(),
    );
  },
);
final queueCounts = FutureProvider.autoDispose((ref) async {
  final updates = SyncEvents.instance;
  Timer? timer;
  void reload(void _) {
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 500), ref.invalidateSelf);
  }

  final a = updates.localChanges.listen(reload),
      b = updates.changes.listen(reload);
  ref.onDispose(() {
    timer?.cancel();
    a.cancel();
    b.cancel();
  });
  return Future.wait([
    CalendarioDB.db.pendingCount(),
    NotasDB.instance.pendingCount(),
  ]);
});
const sections = [
  'Hoy',
  'Buscar',
  'Conexión y copias',
  'Avisos',
  'Jornada y permisos',
  'Comparar',
  'Cambios de turno',
  'Series y calendarios',
  'Año',
  'Archivos e importación',
];
const symbols = [
  Icons.today,
  Icons.search,
  Icons.cloud_sync_outlined,
  Icons.notifications_outlined,
  Icons.work_outline,
  Icons.view_week_outlined,
  Icons.swap_horiz,
  Icons.repeat,
  Icons.calendar_month,
  Icons.attach_file,
];

class Planner extends ConsumerStatefulWidget {
  const Planner({super.key, this.initial = 0});
  final int initial;
  @override
  ConsumerState<Planner> createState() => _Planner();
}

class _Planner extends ConsumerState<Planner> {
  late int section = widget.initial.clamp(0, sections.length - 1);
  DateTime now = DateTime.now();
  late int year = now.year;
  late final Timer clock;
  late final AppLifecycleListener life;
  late final StreamSubscription<void> changes;
  final search = TextEditingController();
  final focus = FocusNode();
  SharedPreferences? prefs;
  List<Entry> items = [];
  List<Task> notes = [];
  List<CuadranteDay> shifts = [];
  List<CloudEvent> remote = [];
  List<String> issues = [];
  List<Json> records = [];
  Set<String> selected = {};
  String query = '', source = '';
  int pageSize = 80;
  final filters = <String>{};
  bool accepts(Entry e) =>
      (!filters.contains('Turnos') || e.shift) &&
      (!filters.contains('Con aviso') || e.reminder != null) &&
      (!filters.contains('Fin de semana') || e.weekend) &&
      (!filters.contains('Pendientes') || !e.done) &&
      (!filters.contains('Nocturnos') || e.nightMinutes > 0);
  bool loading = true, working = false;
  int generation = 0;
  String get uid => supabaseInitialized
      ? Spaces.client.auth.currentUser?.id ?? 'local'
      : 'local';
  String get bucket => 'planner.v1.$uid';
  String account = '';
  String? snapshot, sessionKey;

  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(minutes: 1), (_) {
      final next = DateTime.now();
      if (next.minute == 0 && !working && mounted) unawaited(run(maintenance));
      if (iso(next) != iso(now)) {
        unawaited(load());
      }
      setState(() => now = next);
    });
    life = AppLifecycleListener(
      onResume: () {
        if (mounted && !working && account == uid && prefs != null) {
          unawaited(
            run(() async {
              await maintenance();
              if (!mounted) return;
              if (uid != 'local' && prefs?.getBool('$bucket.auto') == true) {
                await syncNow();
              } else {
                await load();
              }
            }),
          );
        } else {
          unawaited(load());
        }
      },
    );
    changes = SyncEvents.instance.changes.listen((_) => unawaited(load()));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          load().then((_) async {
            if (mounted && !working && account == uid && prefs != null) {
              await run(maintenance);
            }
          }),
        );
      }
    });
  }

  @override
  void dispose() {
    clock.cancel();
    life.dispose();
    changes.cancel();
    focus.dispose();
    search.dispose();
    super.dispose();
  }

  void update(VoidCallback f) {
    if (mounted) setState(f);
  }

  void toast(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> run(Future<void> Function() work) async {
    if (working || account != uid) return;
    setState(() => working = true);
    try {
      await work();
    } on FormatException catch (e) {
      toast(e.message);
    } catch (_) {
      toast(
        'No se pudo completar. Comprueba los datos, los permisos y la conexión.',
      );
    } finally {
      update(() => working = false);
    }
  }

  Future<void> load() async {
    if (!mounted) return;
    final id = ++generation;
    final user = uid;
    final y = year;
    final mask = ref.read(localVisibilityProvider);
    final spaces = ref.read(activeSpacesProvider);
    setState(() {
      loading = true;
      issues = [];
      if (account != user) {
        sessionKey = null;
        items = [];
        records = [];
        remote = [];
        source = '';
        filters.clear();
        pageSize = 80;
        query = '';
        search.clear();
        notes = [];
        shifts = [];
        selected.clear();
      }
    });
    try {
      final sourceData = await ref.read(plannerSource)(user);
      final encoded = sourceData.payload;
      final store = await SharedPreferences.getInstance();
      final extra = (jsonDecode(encoded ?? '[]') as List).cast<Json>();
      final turns = sourceData.shifts
          .where(
            (t) =>
                t.dateTime != null &&
                (mask?.hiddenLegacy == null ||
                    t.cuadranteName != mask?.hiddenLegacy),
          )
          .toList();
      final all = sourceData.notes
          .where((n) => mask?.showNote(n.syncKey, n.syncRevision) ?? true)
          .toList();
      if (!mounted || id != generation || uid != user) return;
      prefs = store;
      account = user;
      snapshot = encoded;
      shifts = turns;
      notes = all;
      records = extra;
      final rows = <Entry>[
        for (final t in turns)
          if (t.dateTime!.year == y || t.dateTime == DateTime(y, 1, 0))
            Entry.local(t),
      ];
      void addNotes(List<Task> tasks, String name, [String? recordId]) {
        for (final t in RecurrenceService.expandAll(
          tasks,
          DateTime(y),
          DateTime(y + 1),
        )) {
          final d = DateTime.fromMillisecondsSinceEpoch(
            t.startTimeMilliseconds!,
          );
          rows.add(
            Entry(
              d,
              t.title ?? 'Nota',
              name,
              detail: [
                t.site,
                t.notes,
              ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
              start: hh(d),
              end: t.endTimeMilliseconds == null
                  ? ''
                  : hh(
                      DateTime.fromMillisecondsSinceEpoch(
                        t.endTimeMilliseconds!,
                      ),
                    ),
              done: t.isCompleted,
              key: t.syncKey ?? '',
              reminder: t.isAlarmaCreated == true && t.alarmaTimestamp != null
                  ? DateTime.fromMillisecondsSinceEpoch(t.alarmaTimestamp!)
                  : null,
              recordId: recordId,
            ),
          );
        }
      }

      addNotes(all, 'Notas');
      for (final r in extra) {
        if (r['kind'] == 'ics') {
          addNotes(IcsService.importTasks(r['text']), r['name'], r['id']);
        }
        if (r['kind'] == 'leave' || r['kind'] == 'series') {
          for (final day in (r['dates'] as List).cast<String>()) {
            final date = DateTime.parse(day);
            if (date.year == y) {
              rows.add(
                Entry(
                  date,
                  r['name'],
                  r['kind'] == 'leave' ? 'Permisos' : 'Series',
                  key: r['id'],
                  recordId: r['id'],
                ),
              );
            }
          }
        }
      }
      for (final e in await FestivosService.instance.customEvents()) {
        rows.add(
          Entry(e.occurrenceInYear(y), e.nombre, 'Eventos', holiday: true),
        );
      }
      if (!mounted || id != generation || uid != user) return;
      setState(() {
        items = List.of(rows);
        remote = [];
        loading = false;
      });
      final warnings = <String>[];
      final events = <CloudEvent>[];
      if (spaces != null &&
          spaces.uid == user &&
          spaces.calendars.any(
            (c) => c['legacy'] != true && !spaces.hidden.contains(c['id']),
          )) {
        try {
          for (final month in [2, 5, 8, 11]) {
            if (!mounted || id != generation || uid != user) return;
            events.addAll(
              await spaces
                  .month(DateTime(y, month))
                  .timeout(const Duration(seconds: 15)),
            );
          }
        } catch (_) {
          warnings.add('Calendarios en línea incompletos');
        }
      }
      final names = turns.map((t) => t.cuadranteName).toSet();
      for (final e in events) {
        final raw = e.row;
        final end = raw['end_time_ms'];
        final name = e.calendar['name'] as String;
        final duplicate =
            spaces!.calendars.where((c) => c['name'] == name).length > 1 ||
            names.contains(name);
        rows.add(
          Entry(
            DateTime.parse(e.day),
            e.title,
            duplicate
                ? '$name · ${e.calendar['id'].toString().split('-').first}'
                : name,
            start: e.time,
            end: e.note
                ? (end == null
                      ? ''
                      : hh(DateTime.fromMillisecondsSinceEpoch(end)))
                : raw['end_hour'] ?? '',
            shift: !e.note,
            detail: e.note
                ? [raw['content'], raw['site']].whereType<String>().join(' · ')
                : raw['description'] ?? '',
            key: raw['sync_key'] ?? '',
          ),
        );
      }
      final svc = FestivosService.instance;
      try {
        final holidays = await svc
            .holidaysForYear(y)
            .timeout(const Duration(seconds: 6));
        if (holidays.isEmpty) warnings.add('Festivos sin actualizar');
        for (final f in FestivosService.filterFestivos(
          holidays,
          await svc.selectedSubdivision(),
        )) {
          rows.add(Entry(f.date, f.name, 'Festivos', holiday: true));
        }
      } catch (_) {
        warnings.add('Festivos sin actualizar');
      }
      if (!mounted || id != generation || uid != user) return;
      rows.sort((a, b) => a.date.compareTo(b.date));
      setState(() {
        items = rows;
        remote = events;
        issues = warnings;
      });
    } catch (_) {
      if (id == generation) {
        update(() {
          loading = false;
          issues = [
            'No se pudo cargar toda la agenda. Desliza para reintentar.',
          ];
        });
      }
    }
  }

  Future<void> persist(List<Json> next, {bool send = true}) async {
    if (uid != account || prefs == null) throw StateError('Cuenta cambiada');
    final user = uid;
    final expected = snapshot;
    final encoded = jsonEncode(next);
    await PersistenceCoordinator.run(() async {
      final db = await NotasDB.instance.db;
      if (expected == null) {
        await db.insert('planner_local', {'owner': user, 'payload': encoded});
      } else {
        final count = await db.update(
          'planner_local',
          {'payload': encoded},
          where: 'owner=? AND payload=?',
          whereArgs: [user, expected],
        );
        if (count != 1) {
          throw const FormatException(
            'Los datos han cambiado. Actualiza antes de continuar.',
          );
        }
      }
    });
    if (mounted) await load();
    if (send && mounted && uid == user && snapshot == encoded) {
      try {
        await syncPlan();
      } catch (_) {
        toast('Guardado localmente. Sincronización pendiente.');
      }
    }
  }

  Future<void> add(Json data) => persist([
    ...records,
    {'id': eventKey(), 'created': DateTime.now().toIso8601String(), ...data},
  ]);
  Future<void> _sections() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxWidth: 620,
        maxHeight: MediaQuery.sizeOf(context).height * .83,
      ),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            for (final group in const {
              'Agenda': [0, 1, 3, 8],
              'Trabajo': [4, 5, 6],
              'Calendarios y datos': [7, 2, 9],
            }.entries) ...[
              heading(group.key),
              for (final i in group.value)
                ListTile(
                  leading: CalendarMark(symbols[i]),
                  title: Text(sections[i]),
                  selected: i == section,
                  trailing: i == section ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(ctx, i),
                ),
            ],
          ],
        ),
      ),
    );
    if (mounted && choice != null) go(choice);
  }

  void go(int index) {
    setState(() {
      section = index;
      if (index == 0 && year != now.year) {
        year = now.year;
        unawaited(load());
      }
    });
  }

  void showDate(DateTime d) {
    ref.read(focusedMonthProvider.notifier).setFocusedDay(d);
    ref.read(selectedDayProvider.notifier).setSelectedDay(d);
    ref
        .read(selectedDayTurnosProvider.notifier)
        .setTurnos(shifts.where((t) => iso(t.dateTime!) == iso(d)).toList());
    context.go('/home');
  }

  Widget action(String name, IconData icon, VoidCallback fn) =>
      FilledButton.tonalIcon(
        onPressed: working ? null : fn,
        icon: Icon(icon, size: 19),
        label: Text(name),
      );
  Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 9),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.bold),
    ),
  );
  Widget tile(Entry e) => CalendarCard(
    child: ListTile(
      leading: CalendarMark(
        e.shift
            ? Icons.schedule
            : e.holiday
            ? Icons.celebration_outlined
            : e.done
            ? Icons.task_alt
            : Icons.event_note,
      ),
      title: Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          '${label(e.date)}  ${e.start}${e.end.isEmpty ? '' : ' – ${e.end}'}',
          e.group,
          e.detail,
        ].where((s) => s.isNotEmpty).join(' · '),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () =>
          e.recordId == null ? showDate(e.date) : run(() => openRecord(e)),
    ),
  );
  List<Widget> today() {
    final day = midnight(now);
    final tomorrow = DateTime(day.year, day.month, day.day + 1);
    final today =
        items
            .where(
              (e) =>
                  iso(e.date) == iso(day) ||
                  e.finish?.isAfter(day) == true && e.date.isBefore(day),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final next =
        items.where((e) => e.shift && e.date.isAfter(day) && !e.free).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final tasks = notes.where(
      (n) =>
          !n.isCompleted &&
          (n.startTimeMilliseconds == null || n.isImportant == true),
    );
    return [
      Card(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(MaterialLocalizations.of(context).formatFullDate(now)),
              const SizedBox(height: 8),
              Text(
                '${today.where((e) => e.shift).length} turnos · ${today.where((e) => !e.shift).length} eventos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final e in today.where(
                (e) =>
                    e.shift &&
                    e.begin != null &&
                    e.finish != null &&
                    !now.isBefore(e.begin!) &&
                    now.isBefore(e.finish!),
              )) ...[
                Text(
                  '${e.name} · Quedan ${e.finish!.difference(now).inMinutes} min',
                ),
                LinearProgressIndicator(
                  value:
                      now.difference(e.begin!).inSeconds /
                      e.finish!.difference(e.begin!).inSeconds,
                ),
              ],
              if (next.isNotEmpty)
                Text(
                  'Próximo turno · ${next.first.name} · ${label(next.first.date)} ${next.first.start}',
                ),
            ],
          ),
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final note in [false, true])
            action(
              note ? 'Nota' : 'Turno',
              note ? Icons.note_add_outlined : Icons.more_time,
              () async {
                await openCalendarEntry(context, day, note: note);
                await load();
              },
            ),
          action('Buscar', Icons.search, () => go(1)),
        ],
      ),
      ...today.map(tile),
      if (tasks.isNotEmpty) heading('Pendientes importantes o sin fecha'),
      for (final t in tasks.take(12))
        ListTile(
          title: Text(t.title ?? 'Nota'),
          onTap: () => context.push('/notas'),
        ),
      heading('Mañana'),
      ...items.where((e) => iso(e.date) == iso(tomorrow)).map(tile),
      SwitchListTile(
        title: const Text('Abrir Hoy al iniciar'),
        value: prefs?.getBool('planner.start') ?? false,
        onChanged: (v) async {
          await prefs?.setBool('planner.start', v);
          update(() {});
        },
      ),
    ];
  }

  List<Widget> find() {
    final groups = items.map((e) => e.group).toSet().toList()..sort();
    final results = items
        .where(
          (e) =>
              (source.isEmpty || source == e.group) &&
              accepts(e) &&
              (query.trim().isEmpty || e.matches(query)),
        )
        .toList();
    return [
      TextField(
        controller: search,
        focusNode: focus,
        onChanged: (v) => setState(() {
          query = v;
          pageSize = 80;
        }),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: 'Nombre, lugar, fecha o texto',
          suffixIcon: IconButton(
            tooltip: 'Limpiar',
            icon: const Icon(Icons.clear),
            onPressed: () {
              search.clear();
              setState(() => query = '');
            },
          ),
        ),
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final g in ['', ...groups])
            ChoiceChip(
              label: Text(g.isEmpty ? 'Todos' : g),
              selected: source == g,
              onSelected: (_) => setState(() => source = g),
            ),
        ],
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final name in [
            'Turnos',
            'Con aviso',
            'Fin de semana',
            'Pendientes',
            'Nocturnos',
          ])
            FilterChip(
              label: Text(name),
              selected: filters.contains(name),
              onSelected: (on) => setState(() {
                pageSize = 80;
                if (on) {
                  filters.add(name);
                } else {
                  filters.remove(name);
                }
              }),
            ),
          if (filters.isNotEmpty || source.isNotEmpty)
            TextButton(
              onPressed: () => setState(() {
                filters.clear();
                source = '';
                pageSize = 80;
              }),
              child: const Text('Quitar filtros'),
            ),
        ],
      ),
      heading('${results.length} resultados en $year'),
      ...results.take(pageSize).map(tile),
      if (results.length > pageSize)
        TextButton(
          onPressed: () => setState(() => pageSize += 80),
          child: const Text('Ver más resultados'),
        ),
      if (source.isEmpty && filters.isEmpty)
        for (final n in notes.where(
          (n) =>
              n.startTimeMilliseconds == null &&
              fold('${n.title} ${n.notes} ${n.site}').contains(fold(query)),
        ))
          ListTile(
            title: Text(n.title ?? 'Sin fecha'),
            subtitle: const Text('Sin fecha'),
            onTap: () => context.push('/notas'),
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(activeSpacesProvider, (a, b) {
      if (a != b) unawaited(load());
    });
    final wide = MediaQuery.sizeOf(context).width >= 830;
    final content = account != uid || prefs == null
        ? <Widget>[]
        : switch (section) {
            0 => today(),
            1 => find(),
            2 => connection(),
            3 => notifications(),
            4 => work(),
            5 => compare(),
            6 => exchanges(),
            7 => series(),
            8 => annual(),
            _ => files(),
          };
    final list = ListView(
      key: PageStorageKey(section),
      padding: const EdgeInsets.all(14),
      children: [
        if (working || loading) const LinearProgressIndicator(),
        if (!wide) ...[
          CalendarCard(
            child: ListTile(
              leading: CalendarMark(symbols[section]),
              title: Text(sections[section]),
              subtitle: const Text('Ver todas las secciones'),
              trailing: const Icon(Icons.unfold_more),
              onTap: _sections,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final i in [0, 1, 3])
                ChoiceChip(
                  showCheckmark: false,
                  avatar: Icon(symbols[i], size: 17),
                  label: Text(sections[i]),
                  selected: section == i,
                  onSelected: (_) => go(i),
                ),
            ],
          ),
        ],
        if ([1, 4, 5, 7, 8].contains(section))
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final delta in [-1, 0, 1])
                if (delta == 0)
                  Text('$year', style: Theme.of(context).textTheme.titleLarge)
                else
                  IconButton(
                    tooltip: delta < 0 ? 'Año anterior' : 'Año siguiente',
                    onPressed: () {
                      year += delta;
                      source = '';
                      load();
                    },
                    icon: Icon(
                      delta < 0 ? Icons.chevron_left : Icons.chevron_right,
                    ),
                  ),
            ],
          ),
        for (final issue in issues) Text(issue),
        ...content,
      ],
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
          go(1);
          focus.requestFocus();
        },
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () {
          go(1);
          focus.requestFocus();
        },
        const SingleActivator(LogicalKeyboardKey.keyH, alt: true): () => go(0),
      },
      child: Focus(
        autofocus: true,
        child: CalendarPage(
          child: Scaffold(
            appBar: AppBar(
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Planificador'),
              ),
              leading: IconButton(
                tooltip: 'Calendario',
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.calendar_month),
              ),
              actions: [
                IconButton(
                  tooltip: 'Actualizar',
                  onPressed: () => load(),
                  icon: const Icon(Icons.refresh),
                ),
                IconButton(
                  tooltip: 'Menú',
                  onPressed: () => context.push('/menu'),
                  icon: const Icon(Icons.menu),
                ),
              ],
            ),
            body: SafeArea(
              child: Row(
                children: [
                  if (wide)
                    SizedBox(
                      width: 246,
                      child: ListView(
                        children: [
                          for (var i = 0; i < sections.length; i++)
                            ListTile(
                              selected: section == i,
                              leading: CalendarMark(symbols[i]),
                              title: Text(sections[i]),
                              onTap: () => go(i),
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: CalendarEntrance(
                      key: ValueKey(section),
                      child: RefreshIndicator(onRefresh: load, child: list),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
