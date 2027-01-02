import 'package:calendario2/app/components/calendar_menu.dart';
import 'package:calendario2/app/components/editor_guard.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../config/theme/calendar_surfaces.dart';
import '../../../controllers/ads_provider.dart';
import '../../../controllers/tutorial_provider.dart';
import '../../../data/local/calendar_database.dart';
import '../../../data/local/my_shared_pref.dart';
import '../../../data/model/turno_type.dart';
import '../../roster/wizard.dart';
import '../providers/crear_cuadrante_provider.dart';
import '../services/rotation_engine.dart';

const _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

class AddCuadranteView extends ConsumerStatefulWidget {
  const AddCuadranteView({super.key});
  @override
  ConsumerState<AddCuadranteView> createState() => _Editor();
}

class _Editor extends ConsumerState<AddCuadranteView> {
  late final CrearCuadranteState initial;
  late final TextEditingController name;
  final undo = <List<TurnoType>>[];
  final redo = <List<TurnoType>>[];
  bool saving = false, leaving = false;
  int week = 0;
  bool get editing => initial.cuadranteName.isNotEmpty;
  CrearCuadranteNotifier get notifier =>
      ref.read(crearCuadranteProvider.notifier);
  CrearCuadranteState get current => ref.read(crearCuadranteProvider);
  bool get dirty {
    final s = current;
    return s.cuadranteName != initial.cuadranteName ||
        s.inicialDate != initial.inicialDate ||
        s.endDate != initial.endDate ||
        s.list.length != initial.list.length ||
        s.list.asMap().entries.any((e) => e.value != initial.list[e.key]);
  }

  @override
  void initState() {
    super.initState();
    initial = current;
    name = TextEditingController(text: initial.cuadranteName);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && MySharedPref.getTutoCuadranteFirst()) {
        tutorial(first: true);
      }
    });
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void tutorial({bool first = false}) {
    final controller = ref.read(tutorialControllerProvider);
    if (current.firstTime) return;
    notifier.setFirstTime(true);
    void end() {
      if (mounted) notifier.setFirstTime(false);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (first) {
        controller.firstInstall(
          'cuadrante',
          context: context,
          onCuadranteTutorialFinished: end,
        );
      } else {
        controller.showTutorial(
          context,
          'cuadrante',
          onCuadranteTutorialFinished: end,
        );
      }
    });
  }

  void message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  Future<bool> confirm(String title, String detail, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> close() async {
    if (saving || leaving) return;
    if (dirty &&
        !await confirm(
          '¿Descartar cambios?',
          'Se perderán los cambios de esta edición.',
          'Descartar',
        )) {
      return;
    }
    if (!mounted) return;
    leaving = true;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/crear-cuadrante');
    }
  }

  Future<void> save() async {
    if (saving) return;
    final s = current;
    final title = s.cuadranteName.trim();
    final same = editing && s.cuadranteName == initial.cuadranteName;
    if (title.isEmpty) return message('Escribe un nombre para el cuadrante.');
    if (!same &&
        (title == 'Turnos sueltos' || s.cuadrantesNameList.contains(title))) {
      return message(
        'Ese nombre ya está en uso. Elige otro para guardar una copia.',
      );
    }
    if (same && notifier.copyOnly) {
      return message(
        'Usa otro nombre para crear una rotación sin sustituir los turnos originales.',
      );
    }
    if (s.endDate.isBefore(s.inicialDate)) {
      return message('El fin debe ser igual o posterior al inicio.');
    }
    if (s.list.isEmpty) {
      return message('Añade al menos un turno a la rotación.');
    }
    if (s.list.any((t) => (t.title ?? '').trim().isEmpty)) {
      return message(
        'Los turnos necesitan una abreviatura. Revísalos en Tipos de turno.',
      );
    }
    if (!s.canSubmit) {
      return message(
        'El ciclo admite hasta 366 días y el periodo hasta 3660 días.',
      );
    }
    if (same && !dirty) return close();
    if (editing &&
        !await confirm(
          same ? '¿Actualizar cuadrante?' : '¿Crear una copia?',
          same
              ? 'Se reemplazarán los turnos de «$title» por la rotación del ${_date(s.inicialDate)} al ${_date(s.endDate)}. Las fechas fuera de ese periodo se retirarán.'
              : 'Se guardará «$title» y se conservará «${initial.cuadranteName}».',
          same ? 'Actualizar' : 'Crear copia',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => saving = true);
    try {
      if (!same) notifier.setCuadranteName(title);
      await notifier.cuadranteLoad();
      if (!mounted) return;
      ref.read(adsProvider.notifier).ensureHomeBanner();
      context.go('/home');
    } on RosterChanged {
      if (mounted) {
        message(
          'El cuadrante ya existe o ha cambiado. Vuelve a abrirlo o elige otro nombre.',
        );
      }
    } catch (_) {
      if (mounted) {
        message(
          'No se pudo confirmar el guardado. Revisa tus cuadrantes antes de repetirlo.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> pickDate(bool start) async {
    final d = start ? current.inicialDate : current.endDate;
    final selected = await showDatePicker(
      context: context,
      initialDate: d,
      firstDate: DateTime(d.year < 2000 ? d.year : 2000),
      lastDate: DateTime(d.year > 2050 ? d.year : 2050, 12, 31),
      helpText: start ? 'Inicio del cuadrante' : 'Fin del cuadrante',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (!mounted || selected == null) return;
    week = 0;
    if (start) {
      notifier.setInicialDate(selected);
    } else {
      notifier.setEndDate(selected);
    }
  }

  void change(List<TurnoType> steps) {
    if (steps.length > 366 && steps.length > current.list.length) {
      return message('El ciclo admite hasta 366 días.');
    }
    undo.add(current.list);
    if (undo.length > 60) undo.removeAt(0);
    redo.clear();
    notifier.setPattern(steps);
  }

  void restore(List<List<TurnoType>> from, List<List<TurnoType>> to) {
    to.add(current.list);
    notifier.setPattern(from.removeLast());
  }

  void add(TurnoType type) => change([...current.list, type]);

  Future<void> picker() async {
    final types = current.turnoType;
    if (types.isEmpty) {
      await context.push('/add-turno');
      if (mounted) await notifier.loadInitialData();
      return;
    }
    final type = await showModalBottomSheet<TurnoType>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final t in types)
              ListTile(
                leading: _Token(t),
                title: Text(t.description ?? t.title ?? 'Turno'),
                subtitle: Text(
                  [
                    t.startHour,
                    t.endHour,
                  ].whereType<String>().where((s) => s.isNotEmpty).join(' – '),
                ),
                onTap: () => Navigator.pop(ctx, t),
              ),
          ],
        ),
      ),
    );
    if (mounted && type != null) add(type);
  }

  void move(int i, int delta) {
    final list = current.list.toList();
    list.insert(i + delta, list.removeAt(i));
    change(list);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(crearCuadranteProvider);
    final keys = ref.watch(tutorialControllerProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = Theme.of(context).colorScheme.onSurface,
        accent = CalendarSurfaces.accent(dark),
        muted = ink.withValues(alpha: .68);
    final count = RotationEngine.dayCount(s.inicialDate, s.endDate);
    final copy = editing && s.cuadranteName != initial.cuadranteName;
    final line = CalendarSurfaces.divider(ink);
    final motion = CalendarSurfaces.motion(context);
    Widget card(List<Widget> children) => Material(
      color: CalendarSurfaces.panel(dark),
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    Widget header(String title, [Widget? action]) => Padding(
      padding: const EdgeInsets.fromLTRB(5, 12, 0, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: muted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
    Widget dateField(bool start) => InkWell(
      key: start ? keys.keyButton : keys.keyButton2,
      onTap: () => pickDate(start),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Expanded(
              child: Text(
                start ? 'Inicio' : 'Fin',
                style: TextStyle(color: ink, fontSize: 16),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                _date(start ? s.inicialDate : s.endDate),
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontFamily: 'Roboto',
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                  color: accent,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.calendar_today_outlined, color: accent, size: 17),
          ],
        ),
      ),
    );
    final steps = s.list;
    final types = s.turnoType;
    final days = steps.length;
    final offset = week < count ? week : 0;
    final first = DateTime(
      s.inicialDate.year,
      s.inicialDate.month,
      s.inicialDate.day + offset,
    );
    return EditorGuard(
      dirty: false,
      child: PopScope(
        canPop: !saving && !dirty,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) close();
        },
        child: Scaffold(
          backgroundColor: CalendarSurfaces.background(dark),
          appBar: AppBar(
            backgroundColor: CalendarSurfaces.background(dark),
            centerTitle: true,
            titleSpacing: 0,
            leading: IconButton(
              tooltip: 'Cerrar',
              onPressed: saving ? null : close,
              icon: Icon(Icons.close_rounded, color: ink),
            ),
            title: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                editing ? 'Editar cuadrante' : 'Crear cuadrante',
                style: CalendarSurfaces.title(ink),
              ),
            ),
            actions: [
              IconButton(
                key: keys.keyButton5,
                tooltip: copy ? 'Guardar copia' : 'Guardar cuadrante',
                onPressed: saving ? null : save,
                icon: saving
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.check_circle_rounded, color: accent, size: 30),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: AbsorbPointer(
                  absorbing: saving,
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        card([
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 3,
                            ),
                            child: TextField(
                              controller: name,
                              onChanged: notifier.setCuadranteName,
                              textCapitalization: TextCapitalization.sentences,
                              style: TextStyle(
                                color: ink,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                              decoration: InputDecoration(
                                labelText: 'Nombre del cuadrante',
                                labelStyle: TextStyle(color: muted),
                                floatingLabelStyle: TextStyle(color: accent),
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                ),
                              ),
                            ),
                          ),
                          line,
                          dateField(true),
                          line,
                          dateField(false),
                        ]),
                        if (count < 1 ||
                            count > RotationEngine.maxGeneratedDays ||
                            copy ||
                            notifier.copyOnly)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(5, 8, 5, 0),
                            child: Text(
                              count < 1
                                  ? 'El fin es anterior al inicio.'
                                  : count > RotationEngine.maxGeneratedDays
                                  ? 'El periodo supera los 3660 días.'
                                  : notifier.copyOnly
                                  ? 'Hay turnos sueltos, huecos o fechas repetidas. Para generar una rotación diaria elige un nombre nuevo. Se conservará el original.'
                                  : 'Se guardará una copia con el nuevo nombre.',
                              style: TextStyle(color: ink, fontSize: 13),
                            ),
                          ),
                        header(
                          'Rotación',
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Deshacer',
                                onPressed: undo.isEmpty
                                    ? null
                                    : () => restore(undo, redo),
                                icon: const Icon(Icons.undo_rounded),
                                color: accent,
                              ),
                              IconButton(
                                tooltip: 'Rehacer',
                                onPressed: redo.isEmpty
                                    ? null
                                    : () => restore(redo, undo),
                                icon: const Icon(Icons.redo_rounded),
                                color: accent,
                              ),
                              IconButton(
                                key: keys.keyButton4,
                                tooltip: types.isEmpty
                                    ? 'Crear tipo de turno'
                                    : 'Añadir turno',
                                onPressed: picker,
                                icon: Icon(
                                  Icons.add_circle_outline_rounded,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        card([
                          if (types.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final t in types)
                                    Tooltip(
                                      message:
                                          t.description ?? t.title ?? 'Turno',
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () => add(t),
                                        child: _Token(t, size: 39),
                                      ),
                                    ),
                                ],
                              ),
                            )
                          else
                            TextButton.icon(
                              onPressed: picker,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Crear tipo de turno'),
                            ),
                          line,
                          _cycle(keys.keyButton3, steps, ink, muted, motion),
                        ]),
                        if (days > 0 && count > 0) ...[
                          header(
                            'Vista previa',
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Semana anterior',
                                  onPressed: offset == 0
                                      ? null
                                      : () => setState(() => week = offset - 7),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                  color: accent,
                                ),
                                IconButton(
                                  tooltip: 'Semana siguiente',
                                  onPressed: offset + 7 >= count
                                      ? null
                                      : () => setState(() => week = offset + 7),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                  color: accent,
                                ),
                              ],
                            ),
                          ),
                          card([
                            _preview(
                              first,
                              steps,
                              count,
                              offset,
                              muted,
                              motion,
                            ),
                          ]),
                        ],
                        const SizedBox(height: 14),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              onPressed: () => openRoster(context),
                              icon: Icon(
                                Icons.document_scanner_outlined,
                                color: accent,
                                size: 19,
                              ),
                              label: Text(
                                'Reconocer',
                                style: TextStyle(color: accent),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: tutorial,
                              icon: Icon(
                                Icons.help_outline_rounded,
                                color: accent,
                                size: 19,
                              ),
                              label: Text(
                                'Ayuda',
                                style: TextStyle(color: accent),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cycle(
    Key key,
    List<TurnoType> steps,
    Color ink,
    Color muted,
    Duration motion,
  ) {
    final days = steps.length;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          days == 0
              ? 'Toca los turnos en el orden de tu ciclo'
              : days == 1
              ? 'Ciclo de 1 día'
              : 'Ciclo de $days días',
          style: CalendarSurfaces.title(ink, 15),
        ),
        if (days > 0) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 5,
            runSpacing: 6,
            children: [
              for (int i = 0; i < days; i++)
                TweenAnimationBuilder<double>(
                  key: ValueKey((i, steps[i])),
                  duration: motion,
                  tween: Tween(begin: .80, end: 1),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, child) =>
                      Transform.scale(scale: v, child: child),
                  child: PopupMenuButton<String>(
                    tooltip: 'Día ${i + 1} del ciclo',
                    onSelected: (action) {
                      if (action == 'remove') {
                        change([...steps]..removeAt(i));
                      }
                      if (action == 'copy') {
                        change([...steps]..insert(i + 1, steps[i]));
                      }
                      if (action == 'left') {
                        move(i, -1);
                      }
                      if (action == 'right') {
                        move(i, 1);
                      }
                    },
                    itemBuilder: (_) => [
                      if (i > 0)
                        calendarOption(
                          'left',
                          'Mover antes',
                          Icons.arrow_back_rounded,
                        ),
                      if (i + 1 < days)
                        calendarOption(
                          'right',
                          'Mover después',
                          Icons.arrow_forward_rounded,
                        ),
                      if (days < 366)
                        calendarOption(
                          'copy',
                          'Duplicar día',
                          Icons.copy_rounded,
                        ),
                      calendarOption(
                        'remove',
                        'Quitar día',
                        Icons.remove_circle_outline,
                        destructive: true,
                      ),
                    ],
                    child: _Token(steps[i]),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(
          days == 0
              ? 'Incluye también los días libres.'
              : 'Toca un día para moverlo, duplicarlo o quitarlo.',
          style: TextStyle(color: muted, fontSize: 13),
        ),
      ],
    );
    return Padding(
      key: key,
      padding: const EdgeInsets.all(14),
      child: motion == Duration.zero
          ? content
          : AnimatedSize(
              duration: motion,
              alignment: Alignment.topLeft,
              curve: Curves.easeOutCubic,
              child: content,
            ),
    );
  }

  Widget _preview(
    DateTime first,
    List<TurnoType> steps,
    int count,
    int offset,
    Color muted,
    Duration motion,
  ) {
    final days = steps.length;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: AnimatedSwitcher(
        duration: motion,
        child: Column(
          key: ValueKey(first),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_date(first)} · $count ${count == 1 ? "día" : "días"} en total',
              style: TextStyle(color: muted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (int i = 0; i < 7; i++)
                  Expanded(
                    child: offset + i < count
                        ? _PreviewDay(
                            DateTime(first.year, first.month, first.day + i),
                            steps[(offset + i) % days],
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Token extends StatelessWidget {
  const _Token(this.type, {this.size = 32});
  final TurnoType type;
  final double size;
  @override
  Widget build(BuildContext context) {
    final hex = (type.color ?? '').replaceFirst('#', '');
    final color = Color(
      int.tryParse(hex.length == 6 ? 'ff$hex' : hex, radix: 16) ?? 0xff607d8b,
    );
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .10),
        ),
      ),
      child: FittedBox(
        child: Text(
          type.title?.toUpperCase() ?? '–',
          style: TextStyle(
            fontSize: size * .46,
            fontWeight: FontWeight.w700,
            color: color.computeLuminance() > .18 ? Colors.black : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _PreviewDay extends StatelessWidget {
  const _PreviewDay(this.date, this.type);
  final DateTime date;
  final TurnoType type;
  @override
  Widget build(BuildContext context) {
    const weekdays = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final ink = Theme.of(context).colorScheme.onSurface;
    return Column(
      children: [
        Text(
          weekdays[date.weekday - 1],
          style: TextStyle(fontSize: 12, color: ink.withValues(alpha: .65)),
        ),
        Text('${date.day}', style: CalendarSurfaces.title(ink, 15)),
        const SizedBox(height: 6),
        FittedBox(child: _Token(type, size: 30)),
      ],
    );
  }
}
