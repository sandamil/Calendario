import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calendario2/config/theme/calendar_surfaces.dart';
import 'package:calendario2/app/data/local/my_shared_pref.dart';

import '../../providers/calendar_providers.dart';
import '../../providers/calendar_window.dart';
import '../../utils/civil_day.dart';
import '../../../sync/services/spaces.dart';
part 'calendar_style_sheet.dart';

enum ShiftLabel { code, name, time, nameTime, hours, symbol }

enum EventLabel { label, dot, outline }

enum ShiftTone { normal, vivid, pastel, subtle }

typedef GridStyle = ({
  ShiftLabel shift,
  EventLabel event,
  ShiftTone tone,
  int opacity,
  bool holiday,
  bool weekend,
  bool today,
  bool reverse,
});
const defaultGridStyle = (
  shift: ShiftLabel.code,
  event: EventLabel.label,
  tone: ShiftTone.normal,
  opacity: -1,
  holiday: false,
  weekend: false,
  today: false,
  reverse: false,
);

class GridStyleNotifier extends Notifier<GridStyle> {
  @override
  GridStyle build() {
    final saved = MySharedPref.gridStyle;
    if (saved.length < 3) return defaultGridStyle;
    return (
      opacity: saved.length > 3
          ? (int.tryParse(saved[3]) ?? -1).clamp(-1, 100)
          : -1,
      holiday: saved.contains('holiday'),
      weekend: saved.contains('weekend'),
      today: saved.contains('today'),
      reverse: saved.contains('reverse'),
      shift:
          ShiftLabel.values.where((v) => v.name == saved[0]).firstOrNull ??
          ShiftLabel.code,
      event:
          EventLabel.values.where((v) => v.name == saved[1]).firstOrNull ??
          EventLabel.label,
      tone:
          ShiftTone.values.where((v) => v.name == saved[2]).firstOrNull ??
          ShiftTone.normal,
    );
  }

  Future<void> save(GridStyle next) async {
    await MySharedPref.setGridStyle([
      next.shift.name,
      next.event.name,
      next.tone.name,
      next.opacity.toString(),
      if (next.holiday) 'holiday',
      if (next.weekend) 'weekend',
      if (next.today) 'today',
      if (next.reverse) 'reverse',
    ]);
    if (ref.mounted) state = next;
  }
}

final gridStyleProvider = NotifierProvider<GridStyleNotifier, GridStyle>(
  GridStyleNotifier.new,
);

enum _Action { today, share, pdf, calendars, work, customize, year }

class CalendarViewModeSelector extends ConsumerWidget {
  const CalendarViewModeSelector({
    super.key,
    required this.onToday,
    required this.onWork,
    required this.onShare,
    required this.onPdf,
    required this.onCalendars,
  });
  final VoidCallback onToday, onShare, onPdf, onCalendars, onWork;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(calendarViewModeProvider);
    Future<void> open() async {
      final container = ProviderScope.containerOf(context, listen: false);
      final result = await showGeneralDialog<Object>(
        context: context,
        barrierDismissible: true,
        barrierLabel: MaterialLocalizations.of(context)
            .modalBarrierDismissLabel,
        barrierColor: Colors.black.withValues(alpha: .28),
        transitionDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 230),
        transitionBuilder: (_, a, _, child) => SlideTransition(
          position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
              .animate(
                CurvedAnimation(
                  parent: a,
                  curve: Curves.easeOutCubic,
                  reverseCurve: Curves.easeInCubic,
                ),
              ),
          child: child,
        ),
        pageBuilder: (_, _, _) => UncontrolledProviderScope(
          container: container,
          child: const _Options(),
        ),
      );
      if (!context.mounted) return;
      if (result is CalendarViewMode) {
        ref.read(calendarViewModeProvider.notifier).setMode(result);
      }
      if (result == _Action.work) onWork();
      if (result == _Action.customize) {
        await showModalBottomSheet<void>(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          barrierColor: Colors.transparent,
          showDragHandle: false,
          useSafeArea: true,
          builder: (_) => UncontrolledProviderScope(
            container: container,
            child: const _StyleSheet(),
          ),
        );
      }
      if (result == _Action.year && context.mounted) {
        final month = await showDialog<DateTime>(
          context: context,
          builder: (_) => _YearCard(date: container.read(focusedMonthProvider)),
        );
        if (month != null && context.mounted) {
          container.read(focusedMonthProvider.notifier).setFocusedDay(month);
          container.read(selectedDayProvider.notifier).setSelectedDay(month);
          container
              .read(selectedDayTurnosProvider.notifier)
              .setTurnos(
                indexedShifts(month, container.read(cuadranteMapProvider)),
              );
          container
              .read(calendarViewModeProvider.notifier)
              .setMode(CalendarViewMode.month);
        }
      }
      if (result == _Action.today) onToday();
      if (result == _Action.pdf) onPdf();
      if (result == _Action.share) onShare();
      if (result == _Action.calendars) onCalendars();
    }

    double drag = 0;
    return GestureDetector(
      onHorizontalDragStart: (_) => drag = 0,
      onHorizontalDragUpdate: (d) => drag += d.delta.dx,
      onHorizontalDragEnd: (d) {
        if (drag < -24 || (d.primaryVelocity ?? 0) < -250) open();
      },
      child: IconButton(
        tooltip: 'Opciones del calendario',
        onPressed: open,
        icon: Icon(
          Icons.more_horiz_rounded,
          color: Theme.of(context).colorScheme.onSurface,
          size: 28,
          semanticLabel: switch (mode) {
            CalendarViewMode.month => 'Mes',
            CalendarViewMode.week => 'Semana',
            CalendarViewMode.agenda => 'Agenda',
          },
        ),
      ),
    );
  }
}

class _Options extends ConsumerStatefulWidget {
  const _Options();
  @override
  ConsumerState<_Options> createState() => _OptionsState();
}

class _OptionsState extends ConsumerState<_Options> {
  double distance = 0;
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface,
        accent = CalendarSurfaces.accent(dark);
    final mode = ref.watch(calendarViewModeProvider);
    final spaces = ref.watch(activeSpacesProvider);
    final jobs =
        ref
            .watch(cuadranteMapProvider)
            .values
            .expand((e) => e)
            .map((e) => e.cuadranteName ?? '')
            .toSet()
            .toList()
          ..sort();
    final hidden = ref.watch(hiddenWorkProvider);
    void close(Object action) => Navigator.of(context).pop(action);
    Widget action(IconData icon, String name, Object item) => ListTile(
      leading: Icon(icon, color: ink, size: 21),
      horizontalTitleGap: 10,
      minLeadingWidth: 22,
      minTileHeight: 46,
      title: Text(
        name,
        style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w500),
      ),
      onTap: () => close(item),
    );
    Widget segment(String label, Object value) => Expanded(
      child: Semantics(
        selected: mode == value,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: () => close(value),
          child: AnimatedContainer(
            duration: CalendarSurfaces.motion(context),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              color: mode == value
                  ? accent.withValues(alpha: .14)
                  : Colors.transparent,
            ),
            child: Text(
              label,
              style: TextStyle(
                color: mode == value ? accent : ink,
                fontSize: 15,
                fontWeight: mode == value ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
    Widget heading(String label, _Action add) => Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: InkWell(
              onTap: () => close(add),
              child: Text(label, style: CalendarSurfaces.title(ink, 16)),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Gestionar $label',
          onPressed: () => close(add),
          icon: Icon(Icons.add_circle_outline_rounded, color: accent, size: 21),
        ),
      ],
    );
    Widget check(String label, bool value, ValueChanged<bool>? change) =>
        CheckboxListTile(
          contentPadding: const EdgeInsets.only(left: 6, right: 12),
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          value: value,
          activeColor: accent,
          checkColor: dark ? Colors.black : Colors.white,
          title: Text(label, style: TextStyle(color: ink, fontSize: 15)),
          onChanged: change == null ? null : (v) => change(v == true),
        );
    final line = CalendarSurfaces.divider(ink);
    return SafeArea(
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 12, 10, 12),
          child: GestureDetector(
            onHorizontalDragStart: (_) => distance = 0,
            onHorizontalDragUpdate: (d) => distance += d.delta.dx,
            onHorizontalDragEnd: (d) {
              if (distance > 50 || (d.primaryVelocity ?? 0) > 350) {
                Navigator.pop(context);
              }
            },
            child: Material(
              color: CalendarSurfaces.panel(dark),
              borderRadius: BorderRadius.circular(26),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(
                width: 306,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(top: 6, bottom: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 16, right: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Vista del calendario',
                                style: CalendarSurfaces.title(ink, 18),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Cerrar',
                              icon: Icon(
                                Icons.close_rounded,
                                color: ink,
                                size: 20,
                              ),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                segment('Mes', CalendarViewMode.month),
                                segment('Semana', CalendarViewMode.week),
                              ],
                            ),
                            Row(
                              children: [
                                segment('Año', _Action.year),
                                segment('Agenda', CalendarViewMode.agenda),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      line,
                      action(Icons.today_outlined, 'Hoy', _Action.today),
                      action(
                        Icons.tune_rounded,
                        'Personalizar',
                        _Action.customize,
                      ),
                      action(
                        Icons.picture_as_pdf_outlined,
                        'Imprimir y compartir PDF',
                        _Action.pdf,
                      ),
                      action(
                        Icons.share_outlined,
                        'Compartir calendario',
                        _Action.share,
                      ),
                      line,
                      heading('Mis trabajos', _Action.work),
                      if (jobs.isEmpty)
                        action(
                          Icons.grid_view_rounded,
                          'Crear cuadrante',
                          _Action.work,
                        ),
                      for (final name in jobs)
                        check(
                          name.isEmpty ? 'Turnos sueltos' : name,
                          !hidden.contains('job/$name'),
                          (_) => ref
                              .read(hiddenWorkProvider.notifier)
                              .toggle('job/$name'),
                        ),
                      line,
                      heading('Mis calendarios', _Action.calendars),
                      check(
                        'Notas y eventos locales',
                        !hidden.contains('notes'),
                        (_) => ref
                            .read(hiddenWorkProvider.notifier)
                            .toggle('notes'),
                      ),
                      if (spaces != null)
                        for (final c in spaces.calendars)
                          check(
                            c['name'],
                            !spaces.hidden.contains(c['id']),
                            busy
                                ? null
                                : (show) async {
                                    setState(() => busy = true);
                                    try {
                                      await spaces.visible(c['id'], show);
                                      if (mounted) {
                                        ref.invalidate(spacesProvider);
                                        await ref.read(spacesProvider.future);
                                      }
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.maybeOf(context)
                                            ?.showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'No se pudo actualizar la visibilidad.',
                                                ),
                                              ),
                                            );
                                      }
                                    } finally {
                                      if (mounted) setState(() => busy = false);
                                    }
                                  },
                          ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: dark
                                  ? Colors.black
                                  : Colors.white,
                            ),
                            onPressed: () => close(_Action.calendars),
                            child: const Text('Ver más'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _YearCard extends StatefulWidget {
  const _YearCard({required this.date});
  final DateTime date;
  @override
  State<_YearCard> createState() => _YearState();
}

class _YearState extends State<_YearCard> {
  late int year = widget.date.year;
  @override
  Widget build(BuildContext context) {
    const months = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    final theme = Theme.of(context), dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    return Dialog(
      backgroundColor: CalendarSurfaces.panel(dark),
      insetPadding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 510),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Año anterior',
                    onPressed: year > calendarFirst.year
                        ? () => setState(() => year--)
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      '$year',
                      textAlign: TextAlign.center,
                      style: CalendarSurfaces.title(ink, 20),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Año siguiente',
                    onPressed: year < calendarLast.year
                        ? () => setState(() => year++)
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              for (int i = 0; i < 12; i += 3)
                Row(
                  children: [
                    for (int j = i; j < i + 3; j++)
                      Expanded(
                        child: InkWell(
                          onTap: () =>
                              Navigator.pop(context, DateTime(year, j + 1)),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color:
                                  year == widget.date.year &&
                                      j + 1 == widget.date.month
                                  ? CalendarSurfaces.accent(dark)
                                        .withValues(alpha: .15)
                                  : null,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                FittedBox(
                                  child: Text(
                                    months[j],
                                    style: CalendarSurfaces.title(ink, 14),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                ExcludeSemantics(
                                  child: AspectRatio(
                                    aspectRatio: 1.15,
                                    child: CustomPaint(
                                      painter: _MonthDays(year, j + 1, ink),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthDays extends CustomPainter {
  const _MonthDays(this.year, this.month, this.ink);
  final int year, month;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    final first = DateTime(year, month).weekday - 1,
        last = DateTime(year, month + 1, 0).day;
    for (int d = 1; d <= last; d++) {
      final index = first + d - 1;
      final text = TextPainter(
        text: TextSpan(
          text: '$d',
          style: TextStyle(
            fontFamily: 'Roboto',
            fontSize: size.width / 9.3,
            color: ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        Offset(
          ((index % 7) + .5) * size.width / 7 - text.width / 2,
          (index ~/ 7 + .5) * size.height / 6 - text.height / 2,
        ),
      );
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_MonthDays old) =>
      old.year != year || old.month != month || old.ink != ink;
}
