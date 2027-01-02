import 'package:calendario2/app/components/calendar_page.dart';

import 'dart:convert';

import '../home/utils/edit_guard.dart';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' hide Row;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/local/backup_service.dart';
import '../../data/model/turno_type.dart';
import '../../data/platform_files.dart';
import '../notas/services/android_calendar.dart';
import '../home/providers/calendar_providers.dart';
import '../sync/services/spaces.dart';
import 'calendar_file.dart';
import 'google_api.dart';
import 'ledger.dart';
import 'shared.dart';

CalendarFile decodeAgenda((DateTime, DateTime, Uint8List) args) =>
    CalendarFile(args.$1, args.$2)..read(args.$3);

class MigrationWizard extends ConsumerStatefulWidget {
  const MigrationWizard({super.key});
  @override
  ConsumerState<MigrationWizard> createState() => _Wizard();
}

class _Wizard extends ConsumerState<MigrationWizard> {
  DateTime first = DateTime(DateTime.now().year - 1),
      end = DateTime(DateTime.now().year + 2);
  bool busy = false, ready = false, alarms = true;
  int progress = 0;
  String message = '', target = 'notes', source = '', match = '', filter = '';
  final label = TextEditingController(text: 'Google Calendar');
  List<Appointment> events = [];
  List<String> issues = [];
  List<Candidate>? rows;
  GoogleAgenda? google;
  List<Row> calendars = [];
  TurnoType? type;
  SharedImport? remote;
  Ledger? ledger;
  @override
  void initState() {
    super.initState();
    calendarEditing(true);
  }

  bool get shift => target == 'shift';
  @override
  void dispose() {
    calendarEditing(false);
    google?.client.close();
    label.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      progress = 0;
      message = '';
    });
    try {
      await work();
    } on FormatException catch (e) {
      message = e.message;
    } catch (_) {
      message = remote != null
          ? 'Operación interrumpida tras $progress citas confirmadas. Revisa el historial antes de continuar.'
          : 'No se pudo completar. Comprueba el archivo, la conexión y los permisos de Google.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String title, String detail, String ok) async {
    if (!mounted) return false;
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(title),
            content: Text(detail),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(ok),
              ),
            ],
          ),
        ) ??
        false;
  }

  void input(List<Appointment> data, List<String> warnings) {
    events = data;
    issues = warnings;
    source = data.firstOrNull?.source ?? '';
    rows = null;
    match = '';
    filter = '';
    if (data.isEmpty) message = 'No hay citas válidas en el periodo elegido.';
  }

  Future<void> readFile() async {
    final bytes = await PlatformFiles.pickCalendar();
    if (bytes == null) return;
    final file = await compute(decodeAgenda, (first, end, bytes));
    input(file.events, file.issues);
  }

  Future<void> loadGoogle() async {
    if (!ready) {
      await GoogleAgenda.prepare();
      ready = true;
      message = 'Pulsa Conectar con Google para elegir tu cuenta.';
      return;
    }
    final api = await GoogleAgenda.connect();
    if (!mounted) {
      api.client.close();
      return;
    }
    google?.client.close();
    calendars = [];
    input([], []);
    message = '';
    google = api;
    calendars = await api.calendars();
    if (calendars.isEmpty) message = 'No hay calendarios disponibles.';
  }

  Future<void> fetch(Row c) async {
    final result = await google!.events(c['id'], first, end);
    input(result, []);
  }

  Future<void> createCalendar(Spaces spaces) async {
    var name = source.length > 80 ? '' : source;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Nuevo calendario privado'),
        content: TextFormField(
          initialValue: name,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Nombre del calendario'),
          onChanged: (v) => name = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, name.trim()),
            child: const Text('Crear'),
          ),
        ],
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    if (spaces.calendars.any(
      (v) => v['name'].toString().toLowerCase() == picked.toLowerCase(),
    )) {
      throw const FormatException(
        'Ya existe ese calendario. Selecciónalo en Guardar en.',
      );
    }
    if (Spaces.client.auth.currentUser?.id != spaces.uid) {
      throw const FormatException('Cambió la sesión.');
    }
    final created = await Spaces.call('create', {
      'name': picked,
      'color': '#1976D2',
    });
    if (!mounted) return;
    rows = null;
    target = created['id'];
    remote = SharedImport(spaces.uid, target);
    ref.invalidate(spacesProvider);
    message =
        'Calendario creado. Solo tú tienes acceso hasta que lo compartas.';
  }

  Future<void> analyse() async {
    filter = '';
    final selected = events
        .where((e) => e.source == source && (!shift || e.title == match))
        .toList();
    if (selected.isEmpty || shift && type == null) {
      throw const FormatException(
        'Elige el nombre original y el turno de destino.',
      );
    }
    if (target == 'notes' || shift) {
      if (label.text.trim().isEmpty) {
        throw const FormatException('Escribe un destino.');
      }
      ledger = await Ledger.open(shift);
      rows = await ledger!.preview(
        selected,
        label.text.trim(),
        type: type,
        alarms: alarms,
      );
    } else {
      rows = await remote!.preview(selected);
    }
  }

  void tick(int n) {
    if (mounted) setState(() => progress = n);
  }

  Future<void> refresh() async {
    if (!mounted) return;
    ref.invalidate(cuadranteNamesProvider);
    if (remote != null) {
      ref.invalidate(spacesProvider);
    } else {
      await AndroidCalendar.instance.recover();
    }
  }

  Future<void> save() async {
    if (!mounted) return;
    final n = rows!.where((r) => r.selected).length;
    if (n == 0) return;
    if (!await confirm(
      'Importar $n citas',
      remote != null
          ? 'Destino · ${ref.read(activeSpacesProvider)?.calendars.firstWhere((v) => v['id'] == target)['name']}. Serán visibles para quienes tengan acceso a este calendario. Se guardarán una a una. No se transferirán alarmas.'
          : 'Destino · ${label.text.trim()}\nSe guardará un historial para deshacer este lote. Si tienes sincronización activa, puede propagar los cambios.',
      'Importar',
    )) {
      return;
    }
    if (!mounted) return;
    final count = remote != null
        ? await remote!.apply(rows!, tick)
        : await ledger!.apply(rows!, progress: tick);
    rows = null;
    message =
        'Importadas $count citas. Revisa el historial para deshacer el lote.';
    await refresh();
  }

  Future<void> push(Candidate c) async {
    final old = c.previous!;
    if (old['startTimeMilliseconds'] == null ||
        old['endTimeMilliseconds'] == null) {
      throw const FormatException(
        'Se necesitan una hora de inicio y otra de fin.',
      );
    }
    if (!await confirm(
      'Enviar edición a Google',
      '${c.event.source}\n${c.event.title} → ${old["title"]}\n${old["site"] ?? ""}\n${DateTime.fromMillisecondsSinceEpoch(old["startTimeMilliseconds"])} – ${DateTime.fromMillisecondsSinceEpoch(old["endTimeMilliseconds"])}\nSolo título, lugar y horario. Google puede notificar a invitados. El historial local no revierte este envío.',
      'Autorizar y enviar',
    )) {
      return;
    }
    final api = await GoogleAgenda.connect(edit: true);
    try {
      await ledger!.checkCurrent(c);
      await api.publish(c.event, old);
      await ledger!.published(c);
      message = 'Google ha confirmado la edición. Vuelve a leer el calendario para comparar.';
      rows = null;
      events = [];
    } finally {
      api.client.close();
    }
  }

  Future<void> history() async {
    final local = remote == null ? await Ledger.open(shift) : null;
    final batches = await (remote?.history() ?? local!.history());
    if (batches.isEmpty) {
      message = 'No hay lotes activos en este destino.';
      return;
    }
    if (!mounted) return;
    final item = await showDialog<Row>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(
          shift
              ? 'Lotes de turnos'
              : remote == null
              ? 'Lotes de notas'
              : 'Lotes compartidos',
        ),
        children: [
          for (final b in batches)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, b),
              child: Text(
                '${DateTime.fromMillisecondsSinceEpoch(b["stamp"]).toString().substring(0, 16)} · ${b["n"]} citas',
              ),
            ),
        ],
      ),
    );
    if (item == null ||
        !await confirm(
          'Deshacer ${item["n"]} citas',
          remote == null
              ? 'Se retirarán las altas y se recuperarán las versiones previas. Si hay ediciones posteriores no se modificará el lote.'
              : 'Se retirarán las citas para todos los participantes. Si hay cambios posteriores o se interrumpe la conexión, la operación puede quedar parcial.',
          'Deshacer',
        )) {
      return;
    }
    final n = await (remote?.undo(item['batch']) ?? local!.undo(item['batch']));
    message = 'Se han revertido $n citas.';
    rows = null;
    await refresh();
  }

  Widget button(String text, IconData icon, Future<void> Function() callback) =>
      OutlinedButton.icon(
        onPressed: busy ? null : () => run(callback),
        icon: Icon(icon),
        label: Text(text),
      );
  Widget select<T>(
    String title,
    T? value,
    Map<T, String> values,
    void Function(T) update,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: DropdownButtonFormField<T>(
      key: ValueKey([title, value, values.length].join('/')),
      initialValue: values.containsKey(value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: title,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final e in values.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: busy
          ? null
          : (v) {
              if (v != null) {
                setState(() {
                  update(v);
                  rows = null;
                });
              }
            },
    ),
  );
  Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 9),
    child: Text(
      text,
      style: CalendarSurfaces.title(
        Theme.of(context).colorScheme.onSurface,
        16,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final spaces = ref.watch(activeSpacesProvider);
    final types = shift
        ? ref.watch(turnoTypesProvider).value ?? <TurnoType>[]
        : <TurnoType>[];
    final destinations = {
      'notes': 'Notas · categoría',
      'shift': 'Turnos · cuadrante',
      if (spaces != null)
        for (final c in spaces.writable)
          c['id'] as String: 'Compartido · ${c["name"]}',
    };
    final valid =
        destinations.containsKey(target) &&
        (remote == null || remote!.user == spaces?.uid);
    final list = rows ?? [];
    final selected = list.where((r) => r.selected).length;
    final visible = list
        .where(
          (r) => r.event.title.toLowerCase().contains(filter.toLowerCase()),
        )
        .toList();
    const states = [
      'Nueva',
      'Duplicada',
      'Cambio de origen',
      'Conflicto',
      'Edición local',
    ];
    final controls = <Widget>[
      CalendarCard(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading('1 · Elige el periodo y el origen'),
              const Text(
                'Puedes probar con un archivo sin conectar tu cuenta. Para Google en línea se pedirá acceso de lectura.',
              ),

              button(
                '${dayKey(first)} — ${dayKey(end.subtract(const Duration(hours: 12)))}',
                Icons.date_range,
                () async {
                  final range = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2150),
                    initialDateRange: DateTimeRange(
                      start: first,
                      end: end.subtract(const Duration(hours: 12)),
                    ),
                  );
                  if (range != null) {
                    first = range.start;
                    end = DateTime(
                      range.end.year,
                      range.end.month,
                      range.end.day + 1,
                    );
                    input([], []);
                    message = 'Vuelve a elegir el origen.';
                  }
                },
              ),
              button('Abrir ICS o ZIP de Google', Icons.folder_open, readFile),
              button(
                ready ? 'Conectar con Google' : 'Preparar acceso a Google',
                Icons.cloud_outlined,
                loadGoogle,
              ),
              if (google != null)
                button('Cerrar conexión de Google', Icons.logout, () async {
                  google?.client.close();
                  google = null;
                  calendars = [];
                  input([], []);
                  message = 'Sesión de importación cerrada.';
                }),
              if (calendars.isNotEmpty)
                for (final c in calendars)
                  button(
                    'Leer ${c["summary"]}',
                    Icons.calendar_today,
                    () => fetch(c),
                  ),
              if (!kIsWeb)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => context.push('/calendario-sistema'),
                  child: const Text('Calendarios del teléfono'),
                ),
              const Text(
                'Las series se convierten en citas independientes del periodo elegido. El archivo se lee en este dispositivo.',
              ),
              if (events.isNotEmpty)
                select<String>(
                  'Origen',
                  source,
                  {for (final e in events) e.source: e.source},
                  (v) {
                    source = v;
                    match = '';
                  },
                ),
              if (issues.isNotEmpty)
                ExpansionTile(
                  title: Text('${issues.length} incidencias'),
                  children: [
                    for (final s in issues.take(60)) ListTile(title: Text(s)),
                  ],
                ),
            ],
          ),
        ),
      ),
      CalendarCard(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading('2 · Destino e historial'),
              if (spaces != null)
                button(
                  'Crear calendario privado',
                  Icons.add_circle_outline,
                  () => createCalendar(spaces),
                ),

              select<String>('Guardar en', target, destinations, (v) {
                target = v;
                remote = v == 'notes' || v == 'shift'
                    ? null
                    : SharedImport(spaces!.uid, v);
              }),
              if (!valid)
                const Text('Vuelve a seleccionar un destino disponible.'),
              if (remote == null)
                TextField(
                  controller: label,
                  enabled: !busy,
                  decoration: InputDecoration(
                    labelText: shift
                        ? 'Nombre del cuadrante'
                        : 'Categoría de notas',
                  ),
                  onChanged: (_) => setState(() => rows = null),
                ),
              if (shift && events.isNotEmpty) ...[
                select<String>(
                  'Convertir solo este título',
                  match,
                  {
                    for (final e in events)
                      if (e.source == source) e.title: e.title,
                  },
                  (v) {
                    match = v;
                    type = types
                        .where((t) => t.title?.toLowerCase() == v.toLowerCase())
                        .firstOrNull;
                  },
                ),
                select<TurnoType>('Usar horario y color de', type, {
                  for (final t in types)
                    t: '${t.title} · ${t.startHour}–${t.endHour}',
                }, (v) => type = v),
              ] else if (target == 'notes')
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Conservar el primer aviso compatible'),
                  value: alarms,
                  onChanged: busy
                      ? null
                      : (v) => setState(() {
                          alarms = v;
                          rows = null;
                        }),
                ),
              if (valid) button('Historial y deshacer', Icons.history, history),
              button('Guardar copia local JSON', Icons.save_alt, () async {
                final data = await AppBackupService.createBackupJson();
                await PlatformFiles.saveJson(
                  bytes: utf8.encode(data),
                  fileName:
                      'antes-de-importar-${DateTime.now().millisecondsSinceEpoch}.json',
                  dialogTitle: 'Copia sin cifrar de notas y turnos',
                );
              }),
              if (events.isNotEmpty && valid)
                button('Analizar sin guardar', Icons.preview, analyse),
            ],
          ),
        ),
      ),
      if (rows != null && valid) ...[
        heading('3 · Revisa antes de importar'),
        if (shift)
          Text(
            'Turno de destino · ${type?.title} ${type?.startHour}–${type?.endHour}. Se excluyen solapamientos.',
          ),
        if (remote != null)
          const Text(
            'Solo se añaden citas nuevas. No se modificarán las citas compartidas existentes.',
          ),

        Text(
          [
            for (final state in Decision.values)
              '${states[state.index]} · ${list.where((c) => c.state == state).length}',
          ].join('   '),
        ),
        const Text(
          'Las actualizaciones requieren selección individual. Los conflictos se omiten. El filtro no desmarca las citas ocultas.',
        ),
        TextField(
          decoration: const InputDecoration(labelText: 'Buscar en resultados'),
          onChanged: (v) => setState(() => filter = v),
        ),
        if (selected > visible.where((r) => r.selected).length)
          ListTile(
            title: Text(
              'Seleccionadas fuera del filtro · ${selected - visible.where((r) => r.selected).length}',
            ),
            subtitle: const Text(
              'También se importarán si mantienes la selección.',
            ),
            trailing: TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      final shown = visible.toSet();
                      for (final row in list) {
                        if (!shown.contains(row)) {
                          row.selected = false;
                        }
                      }
                    }),
              child: const Text('Desmarcar'),
            ),
          ),
        TextButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  final all = visible
                      .where((c) => c.state == Decision.fresh)
                      .every((c) => c.selected);
                  for (final c in visible.where(
                    (c) => c.state == Decision.fresh,
                  )) {
                    c.selected = !all;
                  }
                }),
          child: const Text('Marcar o quitar nuevas visibles'),
        ),
      ],
    ];
    return PopScope(
      canPop: !busy,
      child: CalendarPage(
        child: Scaffold(
          appBar: AppBar(
            title: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Migrar calendario'),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(4),
              child: TweenAnimationBuilder<double>(
                duration: CalendarSurfaces.motion(context),
                tween: Tween(
                  begin: 0,
                  end: valid && rows != null
                      ? 1.0
                      : events.isEmpty
                      ? 1 / 3
                      : 2 / 3,
                ),
                builder: (_, value, _) => LinearProgressIndicator(
                  value: value,
                  semanticsLabel: 'Pasos de la importación',
                ),
              ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy) const LinearProgressIndicator(),
                  if (message.isNotEmpty || busy)
                    Semantics(
                      liveRegion: true,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * .16,
                        ),
                        child: SingleChildScrollView(
                          child: Text(
                            busy ? 'Procesando… $progress' : message,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  if (selected > 0 && valid)
                    FilledButton.icon(
                      onPressed: busy ? null : () => run(save),
                      icon: const Icon(Icons.check),
                      label: Text('Importar selección ($selected)'),
                    ),
                ],
              ),
            ),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: controls.length + (valid ? visible.length : 0),
                  itemBuilder: (_, i) {
                    if (i < controls.length) return controls[i];
                    final c = visible[i - controls.length], e = c.event;
                    return CalendarCard(
                      child: CheckboxListTile(
                        value: c.selected,
                        onChanged:
                            busy ||
                                !(c.state == Decision.fresh ||
                                    c.state == Decision.update)
                            ? null
                            : (v) => setState(() => c.selected = v ?? false),
                        title: Text(e.title),
                        isThreeLine: true,
                        subtitle: Text(
                          '${states[c.state.index]} · ${e.start.toString().substring(0, 16)}${e.minutes == null ? "" : " · ${e.minutes} min"}\n${e.place}',
                        ),
                        secondary:
                            c.state == Decision.local &&
                                e.googleId != null &&
                                !e.allDay &&
                                !shift
                            ? IconButton(
                                tooltip: 'Enviar edición a Google',
                                icon: const Icon(Icons.cloud_upload_outlined),
                                onPressed: busy
                                    ? null
                                    : () => run(() => push(c)),
                              )
                            : null,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
