import 'package:calendario2/app/components/calendar_page.dart';

import '../../utils/edit_guard.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

import '../../../../data/local/calendar_database.dart';
import '../../../../data/local/note_actions.dart';
import '../../../../data/local/task_database.dart';
import '../../../../data/model/cuadrante_day.dart';
import '../../../../data/model/task_model.dart';
import '../../../notas/providers/notas_list_provider.dart' show noteBinOwner;
import '../../../notas/services/android_calendar.dart';
import '../../../sync/services/sync_events.dart';
import '../../../sync/services/spaces.dart';
import '../../providers/calendar_window.dart';
import '../../providers/calendar_providers.dart';
import '../../utils/civil_day.dart';
import '../../utils/shift_conflict_dialog.dart';
import 'calendar_entry_sheet.dart';

Task movedNote(Task note, DateTime day) {
  final start = DateTime.fromMillisecondsSinceEpoch(
    note.startTimeMilliseconds!,
  );
  final target = DateTime(
    day.year,
    day.month,
    day.day,
    start.hour,
    start.minute,
    start.second,
    start.millisecond,
  );
  if (target.hour != start.hour || target.minute != start.minute) {
    throw StateError('Hora inexistente');
  }
  final delta = target.millisecondsSinceEpoch - note.startTimeMilliseconds!;
  final result = Task.fromMap(note.toMap())
    ..startTimeMilliseconds = target.millisecondsSinceEpoch;
  if (note.endTimeMilliseconds != null) {
    result.endTimeMilliseconds = note.endTimeMilliseconds! + delta;
  }
  if ((note.alarmaTimestamp ?? 0) > 0) {
    result.alarmaTimestamp = note.alarmaTimestamp! + delta;
  }
  return result;
}

Future<void> openBrush(
  BuildContext context,
  WidgetRef ref,
  DateTime day,
  bool vertical,
  ValueChanged<bool> change,
  bool highContrast,
  ValueChanged<bool> contrast,
) async {
  final owner = noteBinOwner();
  final shifts = ref.read(visibleShiftsProvider)[day] ?? <CuadranteDay>[];
  final notes = ref.read(visibleNotesProvider)[day] ?? <Task>[];
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showModalBottomSheet<Object>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) {
      Widget option(String title, Object value, IconData icon) => ListTile(
        leading: CalendarMark(icon),
        trailing: const Icon(Icons.chevron_right),
        title: Text(title),
        onTap: () => Navigator.pop(ctx, value),
      );
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                DateFormat.yMMMMEEEEd('es').format(day),
                style: CalendarSurfaces.title(
                  Theme.of(ctx).colorScheme.onSurface,
                  18,
                ),
              ),
            ),
            option('Añadir turno', 'shift', Icons.work_outline),
            option('Añadir nota', 'note', Icons.note_add_outlined),
            option('Pintar turnos locales', 'paint', Icons.brush_outlined),
            for (final s in shifts)
              option('Copiar ${s.title} · ${s.cuadranteName}', s, Icons.copy),
            for (final n in notes)
              if (n.id != null &&
                  n.recurrence.isEmpty &&
                  n.systemCalendarId == null &&
                  n.systemCalendarEventId == null)
                option('Mover ${n.title}', n, Icons.drive_file_move_outline),
            SwitchListTile(
              title: const Text('Más contraste en meses contiguos'),
              value: highContrast,
              onChanged: (v) => Navigator.pop(ctx, 'contrast'),
            ),
            SwitchListTile(
              title: const Text('Deslizar en vertical'),
              value: vertical,
              onChanged: (v) => Navigator.pop(ctx, v),
            ),
          ],
        ),
      );
    },
  );
  if (!context.mounted || choice == null || owner != noteBinOwner()) return;
  try {
    if (choice == 'contrast') {
      contrast(!highContrast);
      await (await SharedPreferences.getInstance()).setBool(
        'calendarContrast',
        !highContrast,
      );
      return;
    }
    if (choice is bool) {
      change(choice);
      await (await SharedPreferences.getInstance()).setBool(
        'calendarVertical',
        choice,
      );
      return;
    }
    if (choice == 'note' || choice == 'shift') {
      await openCalendarEntry(context, day, note: choice == 'note');
      return;
    }
    CuadranteDay? template;
    if (choice == 'paint') {
      final types = await ref.read(turnoTypesProvider.future);
      if (!context.mounted) return;
      if (types.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Crea primero un tipo de turno')),
        );
        return;
      }
      template = await showModalBottomSheet<CuadranteDay>(
        context: context,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final t in types)
                ListTile(
                  title: Text('${t.title} · ${t.startHour} – ${t.endHour}'),
                  onTap: () => Navigator.pop(
                    ctx,
                    CuadranteDay(
                      title: t.title,
                      startHour: t.startHour,
                      endHour: t.endHour,
                      description: t.description,
                      color: t.color,
                      cuadranteName: 'Turnos sueltos',
                      dateTime: day,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      if (template == null) return;
    } else if (choice is CuadranteDay) {
      template = choice;
    }
    if (!context.mounted) return;
    final hidden = ref.read(localVisibilityProvider)?.hiddenLegacy;
    final mapBefore = ref.read(cuadranteMapProvider);
    final occupied = <DateTime>{};
    final groups = <String>{'Turnos sueltos'};
    for (final entry in mapBefore.entries) {
      for (final shift in entry.value) {
        final name = shift.cuadranteName;
        if (hidden != null && name == hidden) continue;
        occupied.add(civilDay(entry.key));
        if (name != null && name.trim().isNotEmpty) {
          groups.add(name);
        }
      }
    }
    groups.remove(hidden);
    if (choice == 'paint' && template != null) {
      if (groups.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Activa un cuadrante local para pintar'),
          ),
        );
        return;
      }
      final target = groups.length == 1
          ? groups.first
          : await showModalBottomSheet<String>(
              context: context,
              builder: (ctx) => SafeArea(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    const ListTile(title: Text('Añadir a un cuadrante local')),
                    for (final group in groups)
                      ListTile(
                        title: Text(group),
                        onTap: () => Navigator.pop(ctx, group),
                      ),
                  ],
                ),
              ),
            );
      if (target == null || !context.mounted || owner != noteBinOwner()) return;
      template.cuadranteName = target;
    }

    final days = await Navigator.push<List<DateTime>>(
      context,
      MaterialPageRoute(
        builder: (_) => BrushGrid(
          occupied: occupied,
          day: day,
          single: choice is Task,
          title: choice is Task
              ? 'Mover ${choice.title}'
              : '${template!.title} · ${template.cuadranteName}',
        ),
      ),
    );
    if (!context.mounted ||
        days == null ||
        days.isEmpty ||
        owner != noteBinOwner()) {
      return;
    }
    late Future<void> Function() undo;
    if (choice is Task) {
      if (ref
              .read(localVisibilityProvider)
              ?.showNote(choice.syncKey, choice.syncRevision) ==
          false) {
        return;
      }
      final changes = await NotasDB.instance.editBatch([
        choice,
      ], replacement: movedNote(choice, days.single));
      undo = () async {
        await NotasDB.instance.undoNotes(changes);
        await AndroidCalendar.instance.recover();
      };
      await AndroidCalendar.instance.recover();
    } else {
      final items = [
        for (final d in days)
          CuadranteDay.fromMap(template!.toMap())
            ..id = null
            ..syncKey = null
            ..syncRevision = 0
            ..dateTime = d,
      ];
      final map = ref.read(cuadranteMapProvider);
      final near = {
        for (final d in days)
          for (var i = -1; i <= 1; i++) civilDay(d, i),
      };
      if (!await confirmShiftBatchConflicts(
        context,
        candidates: items,
        existing: near.expand((d) => indexedShifts(d, map)),
      )) {
        return;
      }
      if (!context.mounted || owner != noteBinOwner()) return;
      if (ref.read(localVisibilityProvider)?.hiddenLegacy ==
          template!.cuadranteName) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Activa el calendario de destino antes de guardar'),
          ),
        );
        return;
      }
      final ids = await CalendarioDB.db.addCuadranteItems(items);
      undo = () => CalendarioDB.db.undoAddedItems(items, ids);
    }
    SyncEvents.instance.notify();
    if (!messenger.mounted) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          choice is Task ? 'Nota movida' : 'Turnos añadidos · ${days.length}',
        ),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () async {
            try {
              if (owner != noteBinOwner()) return;
              await undo();
              SyncEvents.instance.notify();
            } catch (_) {
              if (messenger.mounted) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('No se pudo deshacer. Revisa los cambios.'),
                  ),
                );
              }
            }
          },
        ),
      ),
    );
  } catch (_) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo completar. Revisa la fecha y los datos.'),
        ),
      );
    }
  }
}

class BrushGrid extends StatefulWidget {
  const BrushGrid({
    super.key,
    required this.day,
    required this.title,
    required this.single,
    this.occupied = const {},
  });
  final DateTime day;
  final String title;
  final bool single;
  final Set<DateTime> occupied;
  @override
  State<BrushGrid> createState() => _BrushGridState();
}

class _BrushGridState extends State<BrushGrid> {
  @override
  void initState() {
    super.initState();
    calendarEditing(true);
  }

  @override
  void dispose() {
    calendarEditing(false);
    super.dispose();
  }

  late DateTime month = DateTime(widget.day.year, widget.day.month);
  final days = <DateTime>{};
  bool erase = false;
  Offset? last;
  final history = <Set<DateTime>>[], future = <Set<DateTime>>[];
  void checkpoint() {
    if (history.length == 30) {
      history.removeAt(0);
    }
    history.add({...days});
    future.clear();
  }

  void restore(List<Set<DateTime>> from, List<Set<DateTime>> to) =>
      setState(() {
        to.add({...days});
        days
          ..clear()
          ..addAll(from.removeLast());
      });

  @override
  Widget build(BuildContext context) {
    final first = civilDay(month, 1 - month.weekday);
    final colors = Theme.of(context).colorScheme;
    void shift(int n) =>
        setState(() => month = DateTime(month.year, month.month + n));
    void mark(DateTime d, bool start) {
      if (calendarDay(d) != d || widget.single && d == widget.day) return;
      if (start) {
        erase = days.contains(d);
      }
      setState(() {
        if (widget.single) {
          days.clear();
          days.add(d);
        } else if (erase) {
          days.remove(d);
        } else {
          days.add(d);
        }
      });
    }

    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          title: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.title)),
          actions: [
            IconButton(
              tooltip: 'Deshacer selección',
              onPressed: history.isEmpty
                  ? null
                  : () => restore(history, future),
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: 'Rehacer selección',
              onPressed: future.isEmpty ? null : () => restore(future, history),
              icon: const Icon(Icons.redo),
            ),
          ],
          leading: CloseButton(onPressed: () => Navigator.pop(context)),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text(
                widget.single
                    ? 'Toca o arrastra hasta el día de destino'
                    : 'Toca o desliza para marcar y desmarcar días',
              ),
              if (!widget.single)
                Wrap(
                  children: [
                    for (final weeks in [2, 4, 8])
                      TextButton(
                        onPressed: days.isEmpty
                            ? null
                            : () => setState(() {
                                checkpoint();
                                final original = days.toList();
                                for (final d in original) {
                                  for (var w = 1; w < weeks; w++) {
                                    final next = civilDay(d, 7 * w);
                                    if (!next.isAfter(calendarLast)) {
                                      days.add(next);
                                    }
                                  }
                                }
                              }),
                        child: Text('Repetir ×$weeks semanas'),
                      ),
                  ],
                ),
              Row(
                children: [
                  IconButton(
                    onPressed: month.isAfter(calendarFirst)
                        ? () => shift(-1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(DateFormat.yMMMM('es').format(month)),
                    ),
                  ),
                  IconButton(
                    onPressed: month.year == 2050 && month.month == 12
                        ? null
                        : () => shift(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final name in 'LMXJVSD'.split(''))
                    Expanded(child: Center(child: Text(name))),
                ],
              ),
              if (widget.occupied.isNotEmpty)
                const Text('Subrayado · ya hay un turno local visible'),
              LayoutBuilder(
                builder: (context, box) {
                  void hit(Offset p, bool start) {
                    if (p.dx < 0 ||
                        p.dx >= box.maxWidth ||
                        p.dy < 0 ||
                        p.dy >= 288) {
                      return;
                    }
                    mark(
                      civilDay(
                        first,
                        (p.dy / 48).floor() * 7 +
                            (p.dx * 7 / box.maxWidth).floor(),
                      ),
                      start,
                    );
                  }

                  void trace(Offset p) {
                    final previous = last;
                    last = p;
                    if (previous == null || widget.single) {
                      hit(p, false);
                      return;
                    }
                    final n =
                        ((p - previous).distance /
                                (box.maxWidth / 14).clamp(1, 24))
                            .ceil();
                    for (var i = 1; i <= n; i++) {
                      hit(Offset.lerp(previous, p, i / n)!, false);
                    }
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (e) {
                      checkpoint();
                      last = e.localPosition;
                      hit(e.localPosition, true);
                    },
                    onPanStart: (e) => trace(e.localPosition),
                    onPanUpdate: (e) => trace(e.localPosition),
                    child: GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 7,
                      mainAxisExtent: 48,
                      children: [
                        for (var i = 0; i < 42; i++)
                          Builder(
                            builder: (_) {
                              final d = civilDay(first, i);
                              return Semantics(
                                button: true,
                                selected: days.contains(d),
                                label:
                                    DateFormat.yMd('es').format(d) +
                                    (widget.occupied.contains(d)
                                        ? ' con turno'
                                        : ''),
                                onTap: () {
                                  checkpoint();
                                  mark(d, true);
                                },
                                child: Container(
                                  margin: const EdgeInsets.all(2),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    color: days.contains(d)
                                        ? colors.primaryContainer
                                        : null,
                                    border: d == widget.day
                                        ? Border.all(color: colors.primary)
                                        : null,
                                  ),
                                  child: Text(
                                    '${d.day}',
                                    style: TextStyle(
                                      decoration: widget.occupied.contains(d)
                                          ? TextDecoration.underline
                                          : null,
                                      color: days.contains(d)
                                          ? colors.onPrimaryContainer
                                          : d.month == month.month
                                          ? colors.onSurface
                                          : colors.outline,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  );
                },
              ),
              if (days.length > 180)
                const Text('Selecciona como máximo 180 fechas por lote.'),
              FilledButton(
                onPressed: days.isEmpty || days.length > 180
                    ? null
                    : () => Navigator.pop(context, days.toList()..sort()),
                child: Text(
                  widget.single
                      ? 'Mover nota'
                      : 'Guardar turnos · ${days.length}',
                ),
              ),
              Text(
                (days.toList()..sort())
                    .map(DateFormat.yMd('es').format)
                    .join(' · '),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
