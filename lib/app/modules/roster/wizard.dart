import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../data/local/calendar_database.dart';
import '../../data/model/cuadrante_day.dart';
import '../../data/model/turno_type.dart';
import '../crearCuadrante/providers/crear_cuadrante_provider.dart';
import '../home/providers/calendar_providers.dart';
import '../home/utils/shift_conflict_dialog.dart';
import '../home/utils/civil_day.dart';
import '../home/utils/edit_guard.dart';
import '../notas/providers/notas_list_provider.dart' show noteBinOwner;
import '../planner/logic.dart' show label, iso;
import '../planner/planner.dart' show sheetText;
import '../planner/reader_stub.dart'
    if (dart.library.js_interop) '../planner/reader_web.dart';
import '../sync/services/spaces.dart';
import '../sync/services/sync_events.dart';
import 'engine.dart';
import 'photo.dart';

Future<void> openRoster(BuildContext context) =>
    context.push<void>('/reconocer-cuadrante');

final rosterDatabase = Provider<CalendarioDB>((ref) => CalendarioDB.db);

class RosterWizard extends ConsumerStatefulWidget {
  const RosterWizard({super.key});
  @override
  ConsumerState<RosterWizard> createState() => _Wizard();
}

class _Wizard extends ConsumerState<RosterWizard> {
  final input = TextEditingController(),
      name = TextEditingController(text: 'Importado'),
      company = TextEditingController();
  final owner = noteBinOwner();
  String get storage => 'roster.templates.v1.$owner';
  Map<String, dynamic> saved = {};
  List<CuadranteDay> existing = [];
  List<TurnoType> types = [];
  List<String> codes = [];
  Map<String, int> links = {};
  DateTime first = civilDay(DateTime.now()), page = civilDay(DateTime.now());
  String? warning;
  bool ready = false, busy = false;
  int length = 0;
  int? preferredRow;
  String? source;
  List<String>? previous;
  Uint8List? reference;
  bool reading = false;
  List<CuadranteDay> added = [];
  List<int> ids = [];
  @override
  void initState() {
    super.initState();
    calendarEditing(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) run(load);
    });
  }

  @override
  void dispose() {
    calendarEditing(false);
    input.dispose();
    name.dispose();
    company.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      warning = null;
    });
    try {
      check();
      await task();
    } on FormatException catch (e) {
      warning = e.message;
    } catch (_) {
      warning = 'No se pudo completar. Comprueba el documento o vuelve a revisar el cuadrante.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void check() {
    if (!mounted || owner != noteBinOwner()) {
      throw const FormatException(
        'La cuenta ha cambiado. Cierra y vuelve a entrar.',
      );
    }
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    saved =
        jsonDecode(prefs.getString(storage) ?? '{}') as Map<String, dynamic>;
    types = await ref.read(rosterDatabase).getTypeModels();
    existing = await ref.read(rosterDatabase).getCuadranteList();
    check();
    ready = true;
  }

  Future<int?> choose(
    String title,
    List<String> items, {
    int? suggested,
  }) async {
    if (items.isEmpty) {
      throw const FormatException('No hay opciones disponibles.');
    }
    return showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: items.length + 1,
          itemBuilder: (_, i) => i == 0
              ? ListTile(
                  title: Text(
                    title,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                )
              : ListTile(
                  selected: suggested == i - 1,
                  title: Text(items[i - 1]),
                  onTap: () => Navigator.pop(ctx, i - 1),
                ),
        ),
      ),
    );
  }

  Future<DateTime?> date(DateTime init, {DateTime? min, DateTime? max}) =>
      showDatePicker(
        context: context,
        initialDate: init,
        firstDate: min ?? calendarFirst,
        lastDate: max ?? calendarLast,
      );
  void update(List<String> values, {bool keep = false}) {
    if (values.isEmpty ||
        values.length > 366 ||
        values.any((s) => s.length > 36)) {
      throw const FormatException('Usa entre 1 y 366 días con códigos cortos.');
    }
    if (civilDay(first, values.length - 1).isAfter(calendarLast)) {
      throw const FormatException('El intervalo supera diciembre de 2050.');
    }
    previous = null;
    reference = null;
    codes = values;
    length = codes.length;
    page = first;
    if (!keep) links.clear();
    for (final code in codes.toSet()) {
      if (code == '?' || links.containsKey(code)) continue;
      final matches = types.where(
        (t) =>
            t.title?.trim().toUpperCase() == code ||
            t.description?.trim().toUpperCase() == code,
      );
      if (matches.length == 1) links[code] = matches.single.id!;
    }
  }

  Future<void> readText(String raw) async {
    if (raw.length > 150000) {
      throw const FormatException('Recorta la tabla antes de leerla.');
    }
    final rows = parseRows(raw);
    if (rows.isEmpty) {
      throw const FormatException(
        'No se detectaron filas. Prueba otra foto o pega los códigos.',
      );
    }
    final i = await choose('Elige tu fila y revisa los días', [
      for (final row in rows)
        '${row.name} · ${row.cells.length} días\n${row.cells.take(14).join(" ")}',
    ], suggested: preferredRow);
    if (i == null) return;
    check();
    final row = rows[i];
    if (row.ambiguous) {
      input.text = row.cells.join(' ');
      codes = [];
      length = 0;
      throw const FormatException(
        'La fila no coincide con la cabecera. Corrige el texto con ? en cada hueco, comprueba la fecha y pulsa Analizar secuencia.',
      );
    }
    final month = headingMonth(raw.split('\n').take(3).join(' ')) ?? first;
    final d = DateTime(month.year, month.month, row.firstDay);
    final selected = await date(calendarDay(d));
    if (selected == null) return;
    check();
    if (civilDay(selected, row.cells.length - 1).isAfter(calendarLast)) {
      throw const FormatException('La fila supera diciembre de 2050.');
    }
    first = selected;
    preferredRow = i;
    source = null;
    input.text = row.cells.join(' ');
    update(row.cells, keep: company.text.isNotEmpty);
  }

  Future<void> file(bool camera) async {
    late Uint8List bytes;
    String ext = 'jpg';
    if (camera) {
      final image = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 2600,
        maxHeight: 2600,
        requestFullMetadata: false,
      );
      if (image == null) return;
      if (await image.length() > 12000000) {
        throw const FormatException('Máximo 12 MB.');
      }
      bytes = await image.readAsBytes();
    } else {
      final f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf', 'xlsx', 'txt', 'csv'],
      );
      if (f == null) return;
      ext = f.extension?.toLowerCase() ?? '';
      if ((await f.length() ?? 0) > 12000000) {
        throw const FormatException('Máximo 12 MB.');
      }
      bytes = await f.readAsBytes();
    }
    check();
    if (bytes.length > 12000000) throw const FormatException('Máximo 12 MB.');
    if (ext == 'xlsx') {
      await readText(sheetText(bytes, table: true));
      return;
    }
    if (ext == 'txt' || ext == 'csv') {
      final raw = utf8.decode(bytes).replaceAll(RegExp('[;,]'), '\t');
      await readText(raw);
      return;
    }
    if (ext != 'pdf') {
      Uint8List photo;
      if (kIsWeb) {
        try {
          photo = await webPhoto(bytes);
        } catch (_) {
          photo = await compute(normalisePhoto, bytes);
        }
      } else {
        photo = await compute(normalisePhoto, bytes);
      }
      check();
      if (!mounted) return;
      final corners =
          await Navigator.push<(Uint8List, List<Offset>, int, bool)>(
            context,
            MaterialPageRoute(builder: (_) => CropRoster(photo)),
          );
      if (corners == null) return;
      bytes = await compute(rectifyPhoto, corners);
    }
    check();
    if (mounted) setState(() => reading = true);
    late List pages;
    try {
      pages = jsonDecode(
        await tableData(
          bytes,
          ext == 'pdf',
        ).timeout(const Duration(seconds: 100)),
      ) as List;
    } catch (_) {
      throw const FormatException(
        'No se pudo leer la tabla. Recorta una sola fila con los días y comprueba la conexión si es la primera lectura web.',
      );
    } finally {
      reading = false;
    }
    check();
    final n = pages.length == 1
        ? 0
        : await choose('Página', [
            for (var i = 1; i <= pages.length; i++) 'Página $i',
          ]);
    if (n == null) return;
    check();
    final data = pages[n];
    final old = codes;
    await readText(
      data is String
          ? data
          : alignWords([for (final r in data as List) List<Object?>.from(r)]),
    );
    if (!identical(old, codes) && ext != 'pdf') reference = bytes;
  }

  Future<void> local() async {
    final hidden = ref.read(localVisibilityProvider)?.hiddenLegacy;
    final groups =
        existing
            .map((t) => t.cuadranteName)
            .whereType<String>()
            .where((s) => s != hidden)
            .toSet()
            .toList()
          ..sort();
    final i = await choose('Detectar desde un cuadrante', groups);
    if (i == null) return;
    check();
    final group = groups[i];
    final rows =
        existing
            .where((t) => t.cuadranteName == group && t.dateTime != null)
            .toList()
          ..sort((a, b) => a.dateTime!.compareTo(b.dateTime!));
    final end = calendarDay(rows.last.dateTime!);
    final from = await date(
      civilDay(end, -61).isBefore(calendarDay(rows.first.dateTime!))
          ? calendarDay(rows.first.dateTime!)
          : civilDay(end, -61),
      min: calendarDay(rows.first.dateTime!),
      max: end,
    );
    if (from == null) return;
    check();
    if (!mounted) return;
    final cells = <String>[];
    final byDay = <DateTime, String>{};
    for (final t in rows) {
      final d = civilDay(t.dateTime!);
      byDay[d] = byDay.containsKey(d) ? '?' : (t.title ?? '?').toUpperCase();
    }
    for (
      var d = from;
      !d.isAfter(end) && cells.length < 366;
      d = civilDay(d, 1)
    ) {
      cells.add(byDay[d] ?? '?');
    }
    first = from;
    name.text = group;
    source = group;
    input.text = cells.join(' ');
    update(cells);
  }

  Future<void> template(bool save) async {
    if (!save) {
      final keys = saved.keys.toList();
      final i = await choose('Plantilla de empresa', keys);
      if (i == null) return;
      check();
      final v = saved[keys[i]];
      company.text = keys[i];
      preferredRow = v['row'];
      links = Map<String, int>.from(v['links'])
        ..removeWhere((_, id) => id != -1 && !types.any((t) => t.id == id));
      final pattern = List<String>.from(v['codes']);
      if (civilDay(first, pattern.length - 1).isAfter(calendarLast)) {
        throw const FormatException(
          'Elige una fecha de inicio anterior para esta plantilla.',
        );
      }
      input.text = pattern.join(' ');
      source = null;
      update(pattern, keep: true);
      return;
    }
    final key = company.text.trim();
    if (key.isEmpty) {
      throw const FormatException('Escribe un nombre de plantilla.');
    }
    if (saved.containsKey(key) &&
        await choose('¿Sustituir la plantilla?', ['Sustituir', 'Cancelar']) !=
            0) {
      return;
    }
    check();
    final detected = detectCycle(codes);
    final pattern = detected == null
        ? codes
        : List.generate(codes.length, detected.at);
    final prefs = await SharedPreferences.getInstance();
    check();
    if (codes.contains('?')) {
      throw const FormatException(
        'Revisa los huecos antes de guardar una plantilla.',
      );
    }
    final next = {
      ...saved,
      key: {
        'codes': pattern,
        'links': {
          for (final c in codes)
            if (links[c] != null) c: links[c],
        },
        'row': preferredRow,
      },
    };
    if (!await prefs.setString(storage, jsonEncode(next))) {
      throw const FormatException('No se pudo guardar la plantilla.');
    }
    saved = next;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Plantilla guardada en este dispositivo')),
      );
    }
  }

  TurnoType? type(String c) => types.where((t) => t.id == links[c]).firstOrNull;
  Future<void> edit(int i) async {
    final values = {
      ...codes,
      '?',
      for (final t in types) (t.title ?? '?').toUpperCase(),
    }.toList();
    final k = await choose('Día ${label(civilDay(first, i))} · ${codes[i]}', [
      'Falta un día · insertar hueco aquí',
      'Sobra este código · quitar y adelantar el resto',
      for (final v in values) 'Asignar $v',
    ]);
    if (k == null) return;
    final changed = k < 2
        ? correctOffset(codes, i, insert: k == 0)
        : ([...codes]..[i] = values[k - 2]);
    revise(changed);
  }

  void revise(List<String> changed) {
    final old = codes, photo = reference;
    update(changed, keep: true);
    previous = old;
    reference = photo;
    input.text = changed.join(' ');
  }

  void refresh() {
    if (mounted && ref.read(rosterDatabase) != CalendarioDB.db) return;
    SyncEvents.instance.notify();
    if (mounted) {
      ref.invalidate(cuadranteNamesProvider);
      ref.read(crearCuadranteProvider.notifier).loadInitialData();
    }
  }

  Future<void> save() async {
    final group = name.text.trim();
    if (group.isEmpty ||
        group == ref.read(localVisibilityProvider)?.hiddenLegacy) {
      throw const FormatException('Elige un cuadrante visible con nombre.');
    }
    if (!listEquals(codes, tokens(input.text)) &&
        codes.join(' ') != input.text) {
      throw const FormatException('Vuelve a analizar la secuencia.');
    }
    final cycle = detectCycle(codes);
    final batch = <CuadranteDay>[];
    final actual = await ref.read(rosterDatabase).getCuadranteList();
    check();
    final taken = {
      for (final t in actual)
        if (t.cuadranteName == group && t.dateTime != null)
          civilDay(t.dateTime!),
    };
    for (int i = 0; i < length; i++) {
      final d = civilDay(first, i);
      if (taken.contains(d)) continue;
      final c = i < codes.length ? codes[i] : cycle!.at(i);
      if (links[c] == -1) continue;
      final t = type(c);
      if (t == null) {
        throw FormatException('Revisa el código $c antes de importar.');
      }
      batch.add(
        CuadranteDay(
          dateTime: d,
          cuadranteName: group,
          title: t.title,
          description: t.description,
          startHour: t.startHour,
          endHour: t.endHour,
          color: t.color,
        ),
      );
    }
    final nearby = <DateTime>{
      for (final item in batch)
        for (var j = -1; j <= 1; j++) civilDay(item.dateTime!, j),
    };
    final hidden = ref.read(localVisibilityProvider)?.hiddenLegacy;
    final visible = actual.where(
      (t) =>
          t.dateTime != null &&
          nearby.contains(civilDay(t.dateTime!)) &&
          (hidden == null || t.cuadranteName != hidden),
    );
    if (batch.isEmpty) throw const FormatException('No quedan turnos nuevos.');
    if (!mounted) return;
    if (!await confirmShiftBatchConflicts(
      context,
      candidates: batch,
      existing: visible,
    )) {
      return;
    }
    check();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text('Añadir ${batch.length} turnos a $group'),
        content: Text(
          'Del ${label(batch.first.dateTime!)} al ${label(batch.last.dateTime!)}. Se omiten ${length - batch.length} días ocupados o excluidos. Si el cuadrante está vinculado, se sincronizará. Podrás deshacer antes de cerrar esta pantalla.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    check();
    if (group == ref.read(localVisibilityProvider)?.hiddenLegacy) {
      throw const FormatException('El destino ha cambiado.');
    }
    ids = await ref
        .read(rosterDatabase)
        .addCuadranteItems(batch, requireEmptyDays: true);
    added = batch;
    refresh();
  }

  Future<void> undo() async {
    await ref.read(rosterDatabase).undoAddedItems(added, ids);
    added = [];
    ids = [];
    refresh();
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final cycle = detectCycle(codes);
    final last = civilDay(first, length == 0 ? 0 : length - 1);
    final group = name.text.trim();
    final hiddenDestination =
        group ==
        ref.watch(localVisibilityProvider.select((s) => s?.hiddenLegacy));
    final occupied = {
      for (final t in existing)
        if (!hiddenDestination &&
            t.cuadranteName == group &&
            t.dateTime != null)
          civilDay(t.dateTime!): t.title,
    };
    final theme = Theme.of(context);
    final palette = theme.colorScheme;
    final allCodes = codes.toSet().toList();
    final blocked =
        hiddenDestination ||
        group.isEmpty ||
        codes.indexed.any(
          (e) =>
              links[e.$2] == null &&
              !occupied.containsKey(civilDay(first, e.$1)),
        ) ||
        (length > codes.length &&
            (cycle == null || cycle.codes.any((c) => links[c] == null)));
    final dirty =
        input.text != codes.join(' ') && !listEquals(tokens(input.text), codes);
    Widget button(String text, IconData icon, Future<void> Function() action) =>
        OutlinedButton.icon(
          onPressed: busy ? null : () => run(action),
          icon: Icon(icon),
          label: Text(text),
        );
    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    int index(DateTime d) => DateTime.utc(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Reconocer cuadrante')),
        body: SafeArea(
          child: Column(
            children: [
              if (busy && ModalRoute.isCurrentOf(context) == true)
                const LinearProgressIndicator(),
              if (reading) const Text('Leyendo turnos en el dispositivo…'),
              if (warning != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(warning!, style: TextStyle(color: palette.error)),
                ),
              Expanded(
                child: AbsorbPointer(
                  absorbing: busy,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                    children: [
                      if (owner != noteBinOwner())
                        const Text(
                          'Cuenta modificada. Vuelve a abrir el lector.',
                        )
                      else if (!ready)
                        button('Cargar datos', Icons.refresh, load)
                      else if (added.isNotEmpty) ...[
                        title('Se añadieron ${ids.length} turnos'),
                        const Text(
                          'Puedes retirar el lote mientras esta pantalla siga abierta y los turnos no hayan cambiado.',
                        ),
                        button('Deshacer importación', Icons.undo, undo),
                        FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Terminar'),
                        ),
                      ] else ...[
                        title('1 · Origen'),
                        const Text(
                          'Procesamiento local. Incluye la cabecera con los días y elige una sola fila. En la web la primera lectura necesita conexión para descargar el lector.',
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            button(
                              'Cámara',
                              Icons.photo_camera_outlined,
                              () => file(true),
                            ),
                            button(
                              'Foto, PDF o Excel',
                              Icons.attach_file,
                              () => file(false),
                            ),
                            button(
                              'Cuadrante existente',
                              Icons.calendar_month,
                              local,
                            ),
                            if (saved.isNotEmpty)
                              button(
                                'Usar plantilla',
                                Icons.bookmarks_outlined,
                                () => template(false),
                              ),
                          ],
                        ),
                        title('2 · Comprobar la secuencia'),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Primer día de la fila'),
                          subtitle: Text(label(first)),
                          trailing: const Icon(Icons.edit_calendar),
                          onTap: () => run(() async {
                            final d = await date(first);
                            if (d != null) {
                              if (civilDay(
                                d,
                                codes.isEmpty ? 0 : codes.length - 1,
                              ).isAfter(calendarLast)) {
                                throw const FormatException(
                                  'Fecha fuera de rango.',
                                );
                              }
                              first = d;
                              page = d;
                              length = codes.length;
                            }
                          }),
                        ),
                        TextField(
                          controller: input,
                          minLines: 2,
                          maxLines: 5,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            labelText: 'Un código por día',
                            hintText: 'M M T T N N L L L L',
                            helperText: 'Separa con espacios. Usa ? para cada día dudoso.',
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            button(
                              'Analizar secuencia',
                              Icons.analytics_outlined,
                              () async {
                                source = null;
                                update(tokens(input.text), keep: true);
                              },
                            ),
                            button(
                              'Leer tabla pegada',
                              Icons.table_chart_outlined,
                              () => readText(input.text),
                            ),
                          ],
                        ),
                        if (codes.isNotEmpty && !dirty) ...[
                          if (reference != null)
                            button(
                              'Comparar con la foto',
                              Icons.zoom_in,
                              () async {
                                await showDialog<void>(
                                  context: context,
                                  builder: (ctx) => Dialog.fullscreen(
                                    child: Scaffold(
                                      appBar: AppBar(
                                        title: const Text('Foto de referencia'),
                                      ),
                                      body: InteractiveViewer(
                                        maxScale: 10,
                                        child: Center(
                                          child: Image.memory(reference!),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          Text(
                            '${codes.length} días · ${label(first)} – ${label(civilDay(first, codes.length - 1))}',
                          ),
                          const Text(
                            'Toca un día para corregirlo o desplazar la fila desde ese punto.',
                          ),
                          SizedBox(
                            height: 74,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: codes.length,
                              itemBuilder: (_, i) {
                                final d = civilDay(first, i);
                                final issue =
                                    codes[i] == '?' ||
                                    links[codes[i]] == null ||
                                    (cycle != null && codes[i] != cycle.at(i));
                                return Padding(
                                  padding: const EdgeInsets.only(right: 4),
                                  child: OutlinedButton(
                                    onPressed: () => run(() => edit(i)),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: issue
                                          ? palette.errorContainer
                                          : null,
                                      foregroundColor: issue
                                          ? palette.onErrorContainer
                                          : null,
                                    ),
                                    child: Text(
                                      '${d.day}/${d.month}\n${codes[i]}',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          if (previous != null)
                            button('Deshacer corrección', Icons.undo, () async {
                              revise(previous!);
                              previous = null;
                            }),
                          if (cycle != null &&
                              cycle.uncertain(codes).isNotEmpty)
                            button('Revisar posibles errores', Icons.rule, () async {
                              final differences = cycle.uncertain(codes);
                              final k = await choose('Aplicar una sugerencia', [
                                for (final i in differences)
                                  '${label(civilDay(first, i))} · ${codes[i]} → ${cycle.at(i)}',
                              ]);
                              if (k != null) {
                                final i = differences[k];
                                revise([...codes]..[i] = cycle.at(i));
                              }
                            }),
                          if (cycle != null)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Posible ciclo de ${cycle.codes.length} días',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    Text(cycle.codes.join(' · ')),
                                    Text(
                                      '${(cycle.agreement * 100).toStringAsFixed(1)} % de coincidencia sobre ${cycle.observations} días leídos. No mide la precisión del OCR.',
                                    ),
                                    for (final i in cycle.exceptions.take(12))
                                      Text(
                                        '${label(civilDay(first, i))} · ${codes[i]} en lugar de ${cycle.at(i)}',
                                      ),
                                    if (cycle.exceptions.isNotEmpty)
                                      const Text(
                                        'Las excepciones se conservan solo en los días observados.',
                                      ),
                                  ],
                                ),
                              ),
                            )
                          else
                            const Text(
                              'No hay evidencia suficiente para repetir un ciclo. Puedes importar solo lo revisado.',
                            ),
                          title('3 · Asociar turnos'),
                          button(
                            'Crear tipo de turno',
                            Icons.add_alarm,
                            () async {
                              await context.push('/add-turno');
                              check();
                              types = await ref
                                  .read(rosterDatabase)
                                  .getTypeModels();
                              check();
                              links.removeWhere(
                                (_, id) =>
                                    id != -1 && !types.any((t) => t.id == id),
                              );
                              for (final code in allCodes) {
                                final matches = types.where(
                                  (t) => t.title?.toUpperCase() == code,
                                );
                                if (matches.length == 1 && code != '?') {
                                  links.putIfAbsent(
                                    code,
                                    () => matches.single.id!,
                                  );
                                }
                              }
                            },
                          ),

                          for (final c in allCodes)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                links[c] == null
                                    ? Icons.warning_amber
                                    : Icons.check_circle_outline,
                              ),
                              title: Text(c),
                              subtitle: Text(
                                links[c] == -1
                                    ? 'Omitir sin desplazar fechas'
                                    : type(c) == null
                                    ? 'Seleccionar equivalencia'
                                    : '${type(c)!.title} · ${type(c)!.description} · ${type(c)!.startHour} – ${type(c)!.endHour}',
                              ),
                              trailing: const Icon(Icons.expand_more),
                              onTap: () => run(() async {
                                final k = await choose('Equivalencia de $c', [
                                  'Omitir estos días',
                                  for (final t in types)
                                    '${t.title} · ${t.description} · ${t.startHour} – ${t.endHour}',
                                ]);
                                if (k != null) {
                                  links[c] = k == 0 ? -1 : types[k - 1].id!;
                                }
                              }),
                            ),
                          TextField(
                            controller: company,
                            decoration: const InputDecoration(
                              labelText: 'Empresa o plantilla local (opcional)',
                            ),
                          ),
                          button(
                            'Guardar plantilla',
                            Icons.bookmark_add_outlined,
                            () => template(true),
                          ),
                          title('4 · Destino y fechas'),
                          TextField(
                            controller: name,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Cuadrante local',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          if (source != null)
                            const Text(
                              'Para continuar el cuadrante, amplía el periodo. Se respetan los turnos existentes.',
                            ),
                          if (cycle != null)
                            Wrap(
                              spacing: 8,
                              children: [
                                button(
                                  'Solo lectura original',
                                  Icons.history,
                                  () async {
                                    length = codes.length;
                                    page = first;
                                  },
                                ),
                                button(
                                  'Generar hasta…',
                                  Icons.date_range,
                                  () async {
                                    final min = civilDay(
                                          first,
                                          codes.length - 1,
                                        ),
                                        max = calendarDay(civilDay(first, 365));
                                    final d = await date(
                                      last,
                                      min: min,
                                      max: max,
                                    );
                                    if (d != null) {
                                      length = index(d) + 1;
                                      page = d;
                                    }
                                  },
                                ),
                              ],
                            ),
                          title('5 · Vista previa hasta ${label(last)}'),
                          const Text(
                            'Toca un día leído para corregirlo. Azul indica proyección, naranja indica excepción o duda y el tachado indica que ya hay un turno.',
                          ),
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'Mes anterior',
                                icon: const Icon(Icons.chevron_left),
                                onPressed:
                                    DateTime(
                                      page.year,
                                      page.month,
                                    ).isAfter(first)
                                    ? () => setState(
                                        () => page = civilDay(
                                          DateTime(page.year, page.month),
                                          -1,
                                        ),
                                      )
                                    : null,
                              ),
                              Expanded(
                                child: Center(
                                  child: Text(
                                    DateFormat.yMMMM('es').format(page),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Mes siguiente',
                                icon: const Icon(Icons.chevron_right),
                                onPressed:
                                    DateTime(
                                      page.year,
                                      page.month + 1,
                                    ).isAfter(last)
                                    ? null
                                    : () => setState(
                                        () => page = DateTime(
                                          page.year,
                                          page.month + 1,
                                        ),
                                      ),
                              ),
                            ],
                          ),
                          TableCalendar<void>(
                            headerVisible: false,
                            key: ValueKey('${iso(first)}-$length'),
                            locale: 'es_ES',
                            firstDay: first,
                            lastDay: last,
                            focusedDay: page,
                            startingDayOfWeek: StartingDayOfWeek.monday,
                            rowHeight: 60,
                            headerStyle: const HeaderStyle(
                              formatButtonVisible: false,
                              titleCentered: true,
                            ),
                            availableGestures:
                                AvailableGestures.horizontalSwipe,
                            onPageChanged: (d) => setState(
                              () => page =
                                  d.year == first.year && d.month == first.month
                                  ? first
                                  : DateTime(d.year, d.month),
                            ),
                            onDaySelected: (d, _) {
                              final i = index(d);
                              if (i >= 0 && i < codes.length) {
                                run(() => edit(i));
                              }
                            },
                            calendarBuilders: CalendarBuilders<void>(
                              prioritizedBuilder: (_, d, focus) {
                                final i = index(d);
                                if (i < 0 || i >= length) {
                                  return const SizedBox.shrink();
                                }
                                final predicted = i >= codes.length;
                                final code = predicted
                                    ? cycle!.at(i)
                                    : codes[i];
                                final exists = occupied.containsKey(
                                  civilDay(d),
                                );
                                final issue =
                                    links[code] == null ||
                                    code == '?' ||
                                    (cycle?.exceptions.contains(i) ?? false);
                                return Tooltip(
                                  message: exists
                                      ? 'Ya existe ${occupied[civilDay(d)]}'
                                      : code,
                                  child: Container(
                                    margin: const EdgeInsets.all(2),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(9),
                                      color: issue
                                          ? Colors.orange.withValues(alpha: .28)
                                          : predicted
                                          ? Colors.blue.withValues(alpha: .22)
                                          : palette.surfaceContainerHighest,
                                    ),
                                    child: FittedBox(
                                      child: Column(
                                        children: [
                                          Text('${d.day}'),
                                          Text(
                                            links[code] == -1 ? '–' : code,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              decoration: exists
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          if (hiddenDestination || group.isEmpty)
                            const Text('Indica un cuadrante local visible.')
                          else if (blocked)
                            const Text(
                              'Asocia u omite los códigos sin resolver para continuar.',
                            ),
                          FilledButton.icon(
                            onPressed: blocked || busy ? null : () => run(save),
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('Comparar y revisar importación'),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
