import 'reader_panel.dart';
import '../../../config/theme/calendar_surfaces.dart';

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
import 'grid.dart' as grid;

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
  final history =
      <({List<String> codes, Map<String, String> aliases, Set<int> low})>[];
  Map<String, String> aliases = {};
  grid.Layout? layout;
  Set<int> lowConfidence = {};
  int option = 0;
  List<Rotation> candidates = [];
  Rotation? get chosen => candidates.elementAtOrNull(option);
  bool get canExtend =>
      safeProjection(codes, chosen) && option == 0 && lowConfidence.isEmpty;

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
    history.clear();
    lowConfidence = {};
    candidates = rotations(values);
    option = 0;

    reference = null;
    codes = values;
    length = codes.length;
    page = first;
    if (!keep) {
      links.clear();
      aliases.clear();
      layout = null;
    }
    for (final code in codes.toSet()) {
      if (code == '?' || links.containsKey(code)) continue;
      final matches = types.where(
        (t) =>
            t.title?.trim().toUpperCase() == code ||
            (t.startHour != null &&
                t.endHour != null &&
                '${t.startHour}-${t.endHour}' == code.replaceAll('–', '-')) ||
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
      candidates = [];
      history.clear();
      lowConfidence = {};
      reference = null;
      input.text = row.cells.join(' ');
      codes = [];
      length = 0;
      throw const FormatException(
        'La fila no coincide con la cabecera. Corrige el texto con ? en cada hueco, comprueba la fecha y pulsa Analizar secuencia.',
      );
    }
    final month =
        headingMonth(raw.split('\n').take(3).join(' ')) ??
        (codes.isNotEmpty ? civilDay(first, codes.length) : first);
    final d = DateTime(month.year, month.month, row.firstDay);
    if (d.month != month.month) {
      throw const FormatException(
        'La fecha inicial no existe en el mes detectado. Comprueba el mes.',
      );
    }
    final selected = await date(calendarDay(d));
    if (selected == null) return;
    check();
    if (civilDay(selected, row.cells.length - 1).isAfter(calendarLast)) {
      throw const FormatException('La fila supera diciembre de 2050.');
    }
    if (await acceptRow(selected, row.cells)) preferredRow = i;
  }

  Future<bool> acceptRow(DateTime selected, List<String> cells) async {
    var append = false;
    if (codes.isNotEmpty && selected == civilDay(first, codes.length)) {
      final answer = await choose(
        'La fila continúa el periodo anterior. Comprueba que sea la misma persona.',
        ['Unir los dos periodos', 'Usar solo la nueva fila'],
      );
      if (answer == null) return false;
      append = answer == 0;
    }
    final prior = lowConfidence;
    final values = append ? [...codes, ...cells] : cells;
    if (values.isEmpty ||
        values.length > 366 ||
        values.any((c) => c.length > 36) ||
        civilDay(
          append ? first : selected,
          values.length - 1,
        ).isAfter(calendarLast)) {
      throw const FormatException(
        'Revisa el intervalo y los códigos. Máximo 366 días.',
      );
    }
    check();
    if (!append) first = selected;
    source = null;
    update(values, keep: append || company.text.trim().isNotEmpty);
    if (append) lowConfidence = prior;
    input.text = values.join(' ');
    return true;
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
    Uint8List? original;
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
      (List<Offset>, int, bool)? previous;
      while (true) {
        check();
        if (!mounted) return;
        final corners =
            await Navigator.push<(Uint8List, List<Offset>, int, bool)>(
              context,
              MaterialPageRoute(
                builder: (_) => CropRoster(photo, previous: previous),
              ),
            );
        if (corners == null) return;
        previous = (List.of(corners.$2), corners.$3, corners.$4);
        final raw = await compute(rectifyPhoto, (
          corners.$1,
          corners.$2,
          corners.$3,
          false,
        ));
        final prepared = await compute(grid.prepareGrid, raw);
        check();
        original = prepared.$1;
        final mode = await choose('Cómo leer la foto', [
          'Tabla automática con cabecera',
          'Ajustar cuadrícula y elegir una fila',
          'Leer sin enderezar',
        ]);
        if (mode == null) continue;
        if (mode == 2) original = raw;
        if (mode == 1) {
          if (!mounted) return;
          final result = await Navigator.push<(grid.Layout, bool)>(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  grid.GridReview(prepared.$1, layout ?? prepared.$2),
            ),
          );
          if (result == null) continue;
          final g = result.$1;
          final tiles = await compute(grid.extractRow, (prepared.$1, g));
          List<String> cells = tiles.$2;
          final review = <int>{};
          if (!result.$2) {
            final image = corners.$4
                ? await compute(grid.enhance, tiles.$1)
                : tiles.$1;
            if (mounted) setState(() => reading = true);
            try {
              final data = jsonDecode(
                await tableData(
                  image,
                  false,
                  tiles: g['days']!,
                ).timeout(const Duration(seconds: 100)),
              ) as List;
              cells = grid.readTiles(data.single as List, g['days']!);
              for (final w in (data.single as List).whereType<List>()) {
                if (w.length > 4 && w[0] != '?' && (w[4] as num) < 75) {
                  review.add((w[1] as num) ~/ 96);
                }
              }
            } finally {
              if (mounted) setState(() => reading = false);
            }
          }
          check();
          final month = codes.isEmpty ? first : civilDay(first, codes.length);
          final suggested = DateTime(month.year, month.month, g['first']!);
          final start = await date(
            calendarDay(suggested.month == month.month ? suggested : month),
          );
          if (start == null) return;
          if (await acceptRow(start, cells)) {
            layout = g;
            reference = prepared.$1;
            lowConfidence = {
              ...lowConfidence,
              for (final i in review) codes.length - cells.length + i,
            };
            preferredRow = g['row'];
          }
          return;
        }
        bytes = corners.$4 ? await compute(grid.enhance, original) : original;
        break;
      }
      if (!mounted) return;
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
    if (!identical(old, codes) && ext != 'pdf') reference = original;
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
      layout = v['grid'] == null ? null : Map<String, int>.from(v['grid']);
      aliases = Map<String, String>.from(v['aliases'] ?? {});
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
    final detected = canExtend ? chosen : null;
    final pattern = detected == null
        ? codes
        : List.generate(codes.length, detected.at);
    final prefs = await SharedPreferences.getInstance();
    check();
    if (codes.any((c) => c.contains('?')) || lowConfidence.isNotEmpty) {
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
        if (layout != null) 'grid': layout,
        'aliases': aliases,
        'observed': codes,
        'start': iso(first),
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
      'Cambiar varios días desde aquí',
      if (codes[i] != '?')
        'Sustituir todas las apariciones de ${codes[i]} y recordar',
    ]);
    if (k == null) return;
    if (k >= values.length + 2) {
      final all = k == values.length + 3;
      final end = all
          ? null
          : await date(
              civilDay(first, i),
              min: civilDay(first, i),
              max: civilDay(first, codes.length - 1),
            );
      if (!all && end == null) return;
      final target = await choose('Selecciona el código', values);
      if (target == null) return;
      final code = values[target];
      final from = codes[i];
      revise([
        for (int j = 0; j < codes.length; j++)
          (all ? codes[j] == from : j >= i && !civilDay(first, j).isAfter(end!))
              ? code
              : codes[j],
      ]);
      if (all && code != '?' && code != from) aliases[from] = code;
      return;
    }
    final changed = k < 2
        ? correctOffset(codes, i, insert: k == 0)
        : ([...codes]..[i] = values[k - 2]);
    final prior = lowConfidence;
    revise(changed);
    if (k < 2) {
      lowConfidence = {
        for (final j in prior)
          if (k == 0 || j != i) j < i ? j : j + (k == 0 ? 1 : -1),
      };
    } else {
      lowConfidence.remove(i);
    }
  }

  void revise(List<String> changed) {
    final old = (codes: codes, aliases: {...aliases}, low: lowConfidence),
        photo = reference;
    final past = [...history];
    update(changed, keep: true);
    lowConfidence = {
      for (final i in old.low)
        if (i < changed.length &&
            old.codes.length == changed.length &&
            old.codes[i] == changed[i])
          i,
    };
    history.addAll([...past, old]);
    if (history.length > 40) history.removeAt(0);
    reference = photo;
    input.text = changed.join(' ');
  }

  Future<void> compareTemplate() async {
    final names = saved.keys
        .where((key) => saved[key]['observed'] is List)
        .toList();
    final index = await choose(
      'Comparar por posición desde el primer día',
      names,
    );
    if (index == null) return;
    final snapshot = saved[names[index]];
    final old = List<String>.from(snapshot['observed']);
    final changes = <String>[];
    for (int i = 0; i < old.length || i < codes.length; i++) {
      final a = old.elementAtOrNull(i), b = codes.elementAtOrNull(i);
      if (a != b) {
        changes.add('Día ${i + 1} · ${a ?? "Sin dato"} → ${b ?? "Sin dato"}');
      }
    }
    await choose(
      'Desde ${snapshot["start"]} frente a ${iso(first)}',
      changes.isEmpty ? ['Sin diferencias'] : changes,
    );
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
    final cycle = chosen;
    if (length > codes.length && !canExtend) {
      throw const FormatException('Revisa la rotación antes de ampliar.');
    }
    if (lowConfidence.isNotEmpty) {
      throw const FormatException(
        'Confirma los días marcados antes de importar.',
      );
    }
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
    final cycle = chosen;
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
        lowConfidence.isNotEmpty ||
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
    final dark = theme.brightness == Brightness.dark;
    final accent = CalendarSurfaces.accent(dark);
    Widget button(String text, IconData icon, Future<void> Function() action) =>
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            backgroundColor: accent.withValues(alpha: .11),
            foregroundColor: accent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          onPressed: busy ? null : () => run(action),
          icon: Icon(icon),
          label: Text(text),
        );
    Widget sourceRow(
      String text,
      IconData icon,
      Future<void> Function() action,
    ) => ListTile(
      contentPadding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      leading: Container(
        decoration: BoxDecoration(
          color: accent.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(11),
        ),
        padding: const EdgeInsets.all(8),
        child: Icon(icon, color: accent, size: 21),
      ),
      title: Text(text, style: CalendarSurfaces.title(palette.onSurface, 15)),
      trailing: const Icon(Icons.chevron_right, size: 19),
      onTap: busy ? null : () => run(action),
    );
    int index(DateTime d) => DateTime.utc(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime.utc(first.year, first.month, first.day)).inDays;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: CalendarSurfaces.background(dark),
        appBar: readerBar(context, 'Reconocer cuadrante', busy: busy),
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
                        ReaderPanel('Se añadieron ${ids.length} turnos', [
                          const Text(
                            'Puedes retirar el lote mientras esta pantalla siga abierta y los turnos no hayan cambiado.',
                          ),
                          button('Deshacer importación', Icons.undo, undo),
                          FilledButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Terminar'),
                          ),
                        ]),
                      ] else ...[
                        ReaderPanel(step: 1, 'Elige el origen', [
                          Column(
                            children: [
                              sourceRow(
                                'Cámara',
                                Icons.photo_camera_outlined,
                                () => file(true),
                              ),
                              CalendarSurfaces.divider(palette.onSurface),
                              sourceRow(
                                'Foto, PDF o Excel',
                                Icons.attach_file,
                                () => file(false),
                              ),
                              CalendarSurfaces.divider(palette.onSurface),
                              sourceRow(
                                'Cuadrante existente',
                                Icons.calendar_month,
                                local,
                              ),
                              if (saved.isNotEmpty) ...[
                                CalendarSurfaces.divider(palette.onSurface),
                                sourceRow(
                                  'Usar plantilla',
                                  Icons.bookmarks_outlined,
                                  () => template(false),
                                ),
                              ],
                            ],
                          ),
                          Text(
                            'Incluye la cabecera con los días y selecciona tu fila. La lectura se hace en tu dispositivo. En la web, la primera vez necesitas conexión.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: palette.onSurfaceVariant,
                            ),
                          ),
                        ]),
                        ReaderPanel(step: 2, 'Comprobar la secuencia', [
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
                              helperMaxLines: 3,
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
                                  final entered = tokens(input.text);
                                  if (codes.isEmpty) {
                                    update(entered, keep: true);
                                  } else if (!listEquals(codes, entered)) {
                                    if (lowConfidence.isNotEmpty &&
                                        entered.length != codes.length) {
                                      throw const FormatException(
                                        'Corrige primero las celdas marcadas o desplaza desde una fecha.',
                                      );
                                    }
                                    revise(entered);
                                  }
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
                            if (reference != null) ...[
                              SizedBox(
                                height: 104,
                                child: InteractiveViewer(
                                  maxScale: 12,
                                  child: Image.memory(
                                    reference!,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                              button(
                                'Comparar con la foto',
                                Icons.zoom_in,
                                () async {
                                  await showDialog<void>(
                                    context: context,
                                    builder: (ctx) => Dialog.fullscreen(
                                      child: Scaffold(
                                        appBar: AppBar(
                                          title: const Text(
                                            'Foto de referencia',
                                          ),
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
                            ],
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
                                      lowConfidence.contains(i) ||
                                      specialDay(codes[i]) ||
                                      codes[i] == '?' ||
                                      links[codes[i]] == null ||
                                      (cycle != null &&
                                          codes[i] != cycle.at(i));
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 4),
                                    child: OutlinedButton(
                                      onPressed: () => run(() => edit(i)),
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: codes[i].contains('?')
                                            ? palette.errorContainer
                                            : issue
                                            ? palette.tertiaryContainer
                                            : palette.primaryContainer,
                                        foregroundColor: codes[i].contains('?')
                                            ? palette.onErrorContainer
                                            : issue
                                            ? palette.onTertiaryContainer
                                            : palette.onPrimaryContainer,
                                      ),
                                      child: Text(
                                        '${d.day}/${d.month}\n${codes[i]}${lowConfidence.contains(i) ? " ⚠" : ""}',
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            if (lowConfidence.isNotEmpty)
                              const Text(
                                '⚠ Lectura de baja confianza. Toca el día y confirma su código o corrígelo.',
                              ),
                            if (history.isNotEmpty)
                              button(
                                'Deshacer corrección',
                                Icons.undo,
                                () async {
                                  final last = history.removeLast();
                                  revise(last.codes);
                                  history.removeLast();
                                  aliases = last.aliases;
                                  lowConfidence = last.low;
                                },
                              ),
                            if (codes.any(aliases.containsKey))
                              button(
                                'Revisar correcciones aprendidas',
                                Icons.auto_fix_high,
                                () async {
                                  final keys = codes
                                      .toSet()
                                      .where(aliases.containsKey)
                                      .toList();
                                  final i = await choose(
                                    'Aplicar a toda la fila',
                                    [
                                      for (final k in keys)
                                        '$k → ${aliases[k]}',
                                    ],
                                  );
                                  if (i != null) {
                                    revise([
                                      for (final c in codes)
                                        c == keys[i] ? aliases[c]! : c,
                                    ]);
                                  }
                                },
                              ),
                            if (candidates.length > 1)
                              button('Comparar rotaciones', Icons.compare_arrows, () async {
                                final i = await choose(
                                  'La primera explica mejor la fila',
                                  [
                                    for (final r in candidates)
                                      '${r.codes.length} días · ${(r.agreement * 100).toStringAsFixed(1)} % · ${r.exceptions.length} excepciones\n${r.codes.join(" ")}',
                                  ],
                                  suggested: option,
                                );
                                if (i != null) {
                                  option = i;
                                  length = codes.length;
                                }
                              }),
                            if (cycle != null && !canExtend)
                              const Text(
                                'Proyección bloqueada. Revisa huecos, excepciones y la rotación principal antes de ampliar.',
                              ),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                            if (codes.any(specialDay))
                              const Text(
                                'Posible ausencia, festivo o cambio puntual. Comprueba su equivalencia antes de importar.',
                              ),
                          ],
                        ]),
                        if (codes.isNotEmpty && !dirty) ...[
                          ReaderPanel(step: 3, 'Asociar turnos', [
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
                                leading: RegExp(r'^#[A-F0-9]{6}$').hasMatch(c)
                                    ? CircleAvatar(
                                        backgroundColor: Color(
                                          0xff000000 |
                                              int.parse(
                                                c.substring(1),
                                                radix: 16,
                                              ),
                                        ),
                                      )
                                    : Icon(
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
                                labelText:
                                    'Empresa o plantilla local (opcional)',
                              ),
                            ),
                            button(
                              'Guardar plantilla',
                              Icons.bookmark_add_outlined,
                              () => template(true),
                            ),
                          ]),
                          ReaderPanel(step: 4, 'Destino y fechas', [
                            TextField(
                              controller: name,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Cuadrante local',
                                border: OutlineInputBorder(),
                              ),
                            ),
                            if (saved.values.any((v) => v['observed'] is List))
                              button(
                                'Comparar con una fila guardada',
                                Icons.compare,
                                compareTemplate,
                              ),
                            button(
                              'Ver solo cambios frente al destino',
                              Icons.difference_outlined,
                              () async {
                                final changes = <String>[];
                                final snapshot = {
                                  for (final item in existing)
                                    if (!hiddenDestination &&
                                        item.cuadranteName == group &&
                                        item.dateTime != null)
                                      civilDay(item.dateTime!): item,
                                };
                                for (int i = 0; i < length; i++) {
                                  final day = civilDay(first, i);
                                  final code = i < codes.length
                                      ? codes[i]
                                      : cycle!.at(i);
                                  final old = snapshot[day], next = type(code);
                                  if (links[code] == -1 && old == null) {
                                    continue;
                                  }
                                  if (old == null ||
                                      next == null ||
                                      old.title != next.title ||
                                      old.startHour != next.startHour ||
                                      old.endHour != next.endHour) {
                                    final before = old == null
                                        ? 'Libre'
                                        : '${old.title} ${old.startHour}–${old.endHour}';
                                    final after = links[code] == -1
                                        ? 'Omitido'
                                        : next == null
                                        ? 'Revisar $code'
                                        : '${next.title} ${next.startHour}–${next.endHour}';
                                    changes.add(
                                      '${label(day)} · $before → $after${old == null ? "" : " (se conserva el actual)"}',
                                    );
                                  }
                                }
                                await choose(
                                  'Diferencias · solo consulta',
                                  changes.isEmpty
                                      ? ['Sin diferencias']
                                      : changes,
                                );
                              },
                            ),
                            if (source != null)
                              const Text(
                                'Para continuar el cuadrante, amplía el periodo. Se respetan los turnos existentes.',
                              ),
                            if (canExtend)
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
                                          max = calendarDay(
                                            civilDay(first, 365),
                                          );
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
                          ]),
                          ReaderPanel(
                            step: 5,
                            'Vista previa hasta ${label(last)}',
                            [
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
                                      d.year == first.year &&
                                          d.month == first.month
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
                                        (cycle?.exceptions.contains(i) ??
                                            false);
                                    return Tooltip(
                                      message: exists
                                          ? 'Ya existe ${occupied[civilDay(d)]}'
                                          : code,
                                      child: Container(
                                        margin: const EdgeInsets.all(2),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                          color: issue
                                              ? Colors.orange.withValues(
                                                  alpha: .28,
                                                )
                                              : predicted
                                              ? Colors.blue.withValues(
                                                  alpha: .22,
                                                )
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
                                                      ? TextDecoration
                                                            .lineThrough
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
                                onPressed: blocked || busy
                                    ? null
                                    : () => run(save),
                                icon: const Icon(Icons.fact_check_outlined),
                                label: const Text(
                                  'Comparar y revisar importación',
                                ),
                              ),
                            ],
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
