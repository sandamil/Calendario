import '../../../sync/services/spaces.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../festivos/providers/festivos_provider.dart';
import '../../../../../config/theme/my_colors.dart';
import '../../../../../config/theme/my_fonts.dart';
import '../../../../../config/util/hex_color.dart';
import '../../../../data/model/cuadrante_day.dart';
import '../../../../data/model/task_model.dart';
import '../../providers/calendar_window.dart';
import '../../utils/civil_day.dart';
import 'calendar_brush.dart';
import 'calendar_view_mode_selector.dart';

import 'package:shared_preferences/shared_preferences.dart';

final _gridShifts = Provider.autoDispose(
  (ref) => mergeCalendarDays(
    ref.watch(visibleShiftsProvider),
    ref.watch(cloudEventsProvider),
    null,
  ),
);
final _gridNotes = Provider.autoDispose(
  (ref) => mergeCalendarNotes(
    ref.watch(visibleNotesProvider),
    ref.watch(cloudEventsProvider),
  ),
);

class TableCalendarWidget extends ConsumerStatefulWidget {
  const TableCalendarWidget({super.key, this.onDaySelected, this.onDayTap});

  final void Function(DateTime, DateTime)? onDaySelected;
  final void Function(DateTime, DateTime, Offset)? onDayTap;

  @override
  ConsumerState<TableCalendarWidget> createState() =>
      _TableCalendarWidgetState();
}

class _TableCalendarWidgetState extends ConsumerState<TableCalendarWidget> {
  Offset _lastTapPosition = Offset.zero;
  PageController? _calendarPageController;

  bool highContrast = false;
  bool vertical = true;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) {
        setState(() {
          vertical = prefs.getBool('calendarVertical') ?? true;
          highContrast = prefs.getBool('calendarContrast') ?? false;
        });
      }
    });
  }

  void _onVerticalSwipeEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity;
    final pageController = _calendarPageController;

    if (!mounted ||
        velocity == null ||
        velocity.abs() < 100 ||
        pageController == null ||
        !pageController.hasClients) {
      return;
    }

    // Deslizar hacia arriba avanza; hacia abajo retrocede.
    final delta = velocity < 0 ? 1 : -1;
    final focused = ref.read(focusedMonthProvider);
    final mode = ref.read(calendarViewModeProvider);
    final nextPage = mode == CalendarViewMode.week
        ? civilDay(focused, 7 * delta)
        : DateTime(focused.year, focused.month + delta, 1);

    if (nextPage.isBefore(DateTime(2000, 1, 1)) ||
        nextPage.isAfter(DateTime(2050, 12, 31))) {
      return;
    }

    final currentPage = pageController.page;
    if (currentPage == null ||
        pageController.position.isScrollingNotifier.value) {
      return;
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      pageController.jumpToPage(currentPage.round() + delta);
      return;
    }
    pageController.animateToPage(
      currentPage.round() + delta,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(gridStyleProvider);
    final todayDate = DateTime.now();
    final selectedDay =
        ref.watch(selectedDayProvider) ?? ref.watch(focusedMonthProvider);
    final viewMode = ref.watch(calendarViewModeProvider);
    final focusedMonth = ref.watch(focusedMonthProvider);
    final turnosPorDia = ref.watch(_gridShifts);
    final notasPorDia = ref.watch(_gridNotes);
    final festivosPorDia =
        ref.watch(festivosPorDiaProvider).asData?.value ??
        const <DateTime, List<String>>{};
    final firstWeekday = DateTime(
      focusedMonth.year,
      focusedMonth.month,
      1,
    ).weekday;
    final daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    final weekRows = ((firstWeekday - 1 + daysInMonth) / 7).ceil();
    final compactSixWeeks = viewMode == CalendarViewMode.month && weekRows == 6;

    return Listener(
      // Listener recibe la posición global al bajar el dedo, sin depender
      // de qué GestureDetector gane después la arena de gestos.
      onPointerDown: (event) {
        _lastTapPosition = event.position;
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragEnd: vertical ? _onVerticalSwipeEnd : null,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // table_calendar usa un PageView horizontal con miles de páginas
            // en vista semana. Un ancho fraccionario puede acumular un error
            // de coma flotante en el scrollExtent y disparar una aserción de
            // RenderSliverFillViewport. Ajustamos el viewport a píxeles
            // lógicos enteros; el pequeño margen sobrante queda centrado.
            final pageWidth = constraints.maxWidth.floorToDouble();
            return Align(
              alignment: Alignment.center,
              child: SizedBox(
                width: pageWidth,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.25,
                  child: TableCalendar<CuadranteDay>(
                    locale: 'es_ES',
                    daysOfWeekHeight: 25.h,
                    rowHeight: viewMode == CalendarViewMode.week
                        ? 82.h
                        : compactSixWeeks
                        ? 78.h
                        : 88.h,
                    headerVisible: false,
                    calendarStyle: CalendarStyle(
                      outsideDaysVisible: true,
                      cellMargin: EdgeInsets.symmetric(
                        horizontal: 2.w,
                        vertical: 2.h,
                      ),
                    ),
                    holidayPredicate: (day) {
                      final fecha = DateTime(day.year, day.month, day.day);
                      return festivosPorDia[fecha]?.isNotEmpty ?? false;
                    },

                    firstDay: calendarFirst,
                    lastDay: calendarLast,
                    focusedDay: calendarDay(focusedMonth),
                    calendarFormat: viewMode == CalendarViewMode.week
                        ? CalendarFormat.week
                        : CalendarFormat.month,

                    startingDayOfWeek: StartingDayOfWeek.monday,
                    availableGestures: AvailableGestures.horizontalSwipe,
                    selectedDayPredicate: (d) => isSameDay(selectedDay, d),
                    onDaySelected: (d, f) {
                      widget.onDaySelected?.call(civilDay(d), civilDay(f));
                      widget.onDayTap?.call(
                        civilDay(d),
                        civilDay(f),
                        _lastTapPosition,
                      );
                    },
                    onDayLongPressed: (d, _) => openBrush(
                      context,
                      ref,
                      civilDay(d),
                      vertical,
                      (v) {
                        if (mounted) {
                          setState(() => vertical = v);
                        }
                      },
                      highContrast,
                      (v) {
                        if (mounted) {
                          setState(() => highContrast = v);
                          if (style.opacity >= 0) {
                            ref.read(gridStyleProvider.notifier).save((
                              shift: style.shift,
                              event: style.event,
                              tone: style.tone,
                              opacity: -1,
                              today: style.today,
                              holiday: style.holiday,
                              weekend: style.weekend,
                              reverse: style.reverse,
                            ));
                          }
                        }
                      },
                    ),
                    onCalendarCreated: (pageController) {
                      _calendarPageController = pageController;
                    },
                    onPageChanged: (focusedDay) {
                      ref
                          .read(focusedMonthProvider.notifier)
                          .setFocusedDay(focusedDay);
                      ref
                          .read(selectedDayProvider.notifier)
                          .setSelectedDay(focusedDay);
                      ref
                          .read(selectedDayTurnosProvider.notifier)
                          .setTurnos(
                            ref.read(visibleShiftsProvider)[civilDay(
                                  focusedDay,
                                )] ??
                                [],
                          );
                    },
                    calendarBuilders: CalendarBuilders<CuadranteDay>(
                      prioritizedBuilder: (context, day, page) {
                        final d = civilDay(day);
                        final outside =
                            viewMode == CalendarViewMode.month &&
                            day.month != page.month;
                        final selected = isSameDay(day, selectedDay);
                        final today = isSameDay(day, todayDate);
                        final shifts =
                            turnosPorDia[d] ?? const <CuadranteDay>[];
                        final notes = notasPorDia[d] ?? const <Task>[];
                        final holiday = festivosPorDia[d]?.isNotEmpty ?? false;
                        final fill = selected
                            ? primaryColor.withValues(alpha: .20)
                            : today && style.today
                            ? primaryColor.withValues(alpha: .35)
                            : holiday && style.holiday
                            ? const Color(0xffeb6376).withValues(alpha: .22)
                            : d.weekday >= 6 && style.weekend
                            ? const Color(0xff6799d8).withValues(alpha: .15)
                            : MyColors.cellColor;
                        final cell = Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              alignment: Alignment.topCenter,
                              padding: EdgeInsets.symmetric(vertical: 1.h),
                              decoration: BoxDecoration(
                                color: fill,
                                border: Border.all(
                                  width: selected || today ? 2.w : .7.w,
                                  color: selected || today
                                      ? primaryColor
                                      : MyColors.borderCellColor.withAlpha(150),
                                ),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Text(
                                day.day.toString(),
                                style: CustomTextStyle.numberCalendar.copyWith(
                                  color: holiday
                                      ? const Color(0xFFD32F2F)
                                      : selected || today
                                      ? primaryColor
                                      : MyColors.cellTextColor,
                                ),
                              ),
                            ),
                            if (shifts.isNotEmpty || notes.isNotEmpty)
                              _markers(context, shifts, notes, style),
                          ],
                        );
                        return outside
                            ? Opacity(
                                opacity: style.opacity >= 0
                                    ? style.opacity / 100
                                    : highContrast
                                    ? 0.68
                                    : 0.38,
                                child: cell,
                              )
                            : cell;
                      },
                      dowBuilder: (context, day) {
                        final text = const [
                          'LUN',
                          'MAR',
                          'MIÉ',
                          'JUE',
                          'VIE',
                          'SÁB',
                          'DOM',
                        ][day.weekday - 1];
                        if (day.weekday == DateTime.sunday
                        // || day.weekday == DateTime.saturday
                        ) {
                          return Center(
                            child: Text(
                              text.toUpperCase(),
                              style: const TextStyle(color: Colors.red),
                            ),
                          );
                        }
                        return Center(
                          child: Text(
                            text.toUpperCase(),
                            // style: const TextStyle(color: Colors.red),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _markers(
    BuildContext context,
    List<CuadranteDay> events,
    List<Task> notasDelDia,
    GridStyle style,
  ) {
    final theme = Theme.of(context);
    final total = events.length + notasDelDia.length;
    final markers = LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context);
        final header = scale.scale(16.sp) * 1.3 + 5;
        final doubleLine =
            style.shift == ShiftLabel.nameTime ||
            style.shift == ShiftLabel.hours;
        final row = scale.scale(10.sp) * (doubleLine ? 2.3 : 1.2) + 3;
        final capacity = ((box.maxHeight - header - 1) / row).floor().clamp(
          1,
          4,
        );
        final chips = <Widget>[];
        Widget chip(
          String label,
          Color bg, {
          bool note = false,
          IconData? symbol,
        }) {
          if (symbol != null) {
            return Expanded(
              child: Center(
                child: Icon(symbol, size: 14, color: bg, semanticLabel: label),
              ),
            );
          }
          if (note && style.event == EventLabel.dot) {
            return Expanded(
              child: Center(
                child: Icon(
                  Icons.circle,
                  size: 8,
                  color: theme.colorScheme.onSurface,
                  semanticLabel: label,
                ),
              ),
            );
          }
          final outline = note && style.event == EventLabel.outline;
          final fg = outline
              ? theme.colorScheme.onSurface
              : bg.computeLuminance() > .179
              ? Colors.black
              : Colors.white;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: .5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: outline ? Colors.transparent : bg,
                  border: outline
                      ? Border.all(color: fg.withValues(alpha: .65))
                      : null,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (note) Icon(Icons.notes, size: 10, color: fg),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            height: 1.1,
                            fontSize: 10.sp,
                            color: fg,
                            fontWeight: FontWeight.w700,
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

        final slots =
            capacity - (total > capacity || events.length > 2 ? 1 : 0);
        final shiftSlots =
            (slots - (notasDelDia.isNotEmpty && slots > 1 ? 1 : 0)).clamp(0, 2);
        String short(String s) =>
            s.characters.length > 5 ? '${s.characters.take(4)}…' : s;
        final ordered = style.reverse
            ? (events.toList()..sort(
                (a, b) => (b.startHour ?? '').compareTo(a.startHour ?? ''),
              ))
            : events;
        for (final e in ordered.take(shiftSlots)) {
          final tone = HexColor(e.color ?? '607D8B');
          chips.add(
            chip(
              switch (style.shift) {
                ShiftLabel.symbol => e.description ?? e.title ?? 'Turno',
                ShiftLabel.nameTime =>
                  '${short(e.description?.isNotEmpty == true ? e.description! : e.title ?? "Turno")}\n${e.startHour ?? ""}',
                ShiftLabel.hours when e.startHour?.isNotEmpty == true =>
                  '${e.startHour}\n${e.endHour ?? ""}',
                ShiftLabel.name when e.description?.trim().isNotEmpty == true =>
                  short(e.description!),
                ShiftLabel.time when e.startHour?.isNotEmpty == true =>
                  e.startHour!,
                _ => short((e.title ?? 'Turno').toUpperCase()),
              },
              Color.alphaBlend(
                tone.withValues(
                  alpha: switch (style.tone) {
                    ShiftTone.normal => .5,
                    ShiftTone.vivid => 1,
                    ShiftTone.pastel => .34,
                    ShiftTone.subtle => .19,
                  },
                ),
                theme.brightness == Brightness.dark
                    ? const Color(0xff353535)
                    : const Color(0xffe5e5e5),
              ),
              symbol: style.shift != ShiftLabel.symbol
                  ? null
                  : switch (int.tryParse(
                          (e.startHour ?? '').split(':').first,
                        ) ??
                        -1) {
                      -1 => Icons.coffee_rounded,
                      < 6 || >= 21 => Icons.nightlight_round,
                      < 13 => Icons.wb_sunny_rounded,
                      _ => Icons.wb_twilight_rounded,
                    },
            ),
          );
        }
        for (final n in notasDelDia.take(slots - chips.length)) {
          chips.add(
            chip(
              short(n.title ?? 'Nota'),
              theme.colorScheme.secondaryContainer,
              note: true,
            ),
          );
        }
        if (total > chips.length) {
          chips.add(
            chip(
              '+${total - chips.length}',
              theme.colorScheme.surfaceContainerHighest,
            ),
          );
        }
        return Semantics(
          label: '${events.length} turnos, ${notasDelDia.length} notas',
          child: Padding(
            padding: EdgeInsets.only(top: header, bottom: 1),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: row * chips.length,
                child: Column(children: chips),
              ),
            ),
          ),
        );
      },
    );
    return markers;
  }
}

/// Reutiliza el índice local y copia solo las listas que reciben eventos.
Map<DateTime, List<CuadranteDay>> mergeCalendarDays(
  Map<DateTime, List<CuadranteDay>> local,
  List<CloudEvent> cloud,
  String? hidden,
) {
  if (hidden == null && cloud.isEmpty) return local;
  final result = hidden == null
      ? Map<DateTime, List<CuadranteDay>>.of(local)
      : {
          for (final entry in local.entries)
            entry.key: entry.value
                .where((v) => v.cuadranteName != hidden)
                .toList(),
        };
  for (final e in cloud) {
    if (e.note) continue;
    final d = DateTime.parse(e.day);
    if (hidden == null && identical(result[d], local[d])) {
      result[d] = [...?local[d]];
    }
    (result[d] ??= []).add(
      CuadranteDay(
        dateTime: d,
        title: e.title,
        syncKey: e.row['sync_key'],
        syncRevision: e.row['revision'],
        color: e.displayHex,
        description: e.row['description'],
        startHour: e.row['start_hour'],
        endHour: e.row['end_hour'],
        cuadranteName: e.calendar['name'],
      ),
    );
  }
  return result;
}

Map<DateTime, List<Task>> mergeCalendarNotes(
  Map<DateTime, List<Task>> local,
  List<CloudEvent> cloud,
) {
  if (!cloud.any((e) => e.note)) return local;
  final result = Map<DateTime, List<Task>>.of(local);
  for (final event in cloud.where((e) => e.note)) {
    final day = DateTime.parse(event.day);
    if (identical(result[day], local[day])) result[day] = [...?local[day]];
    result[day]!.add(
      Task(
        title: event.title,
        syncKey: event.row['sync_key'],
        syncRevision: event.row['revision'],
      ),
    );
  }
  return result;
}
