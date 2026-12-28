import '../../../sync/services/spaces.dart';

import 'package:intl/intl.dart';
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
import '../../../notas/services/recurrence_service.dart';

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
  double _horizontalDragDistance = 0;
  bool _horizontalPageChangeTriggered = false;

  Map<DateTime, List<CuadranteDay>>? _cachedCuadranteSource;
  List<Task>? _cachedNotasSource;
  Map<DateTime, List<CuadranteDay>> _cachedTurnosPorDia = {};
  Map<DateTime, List<Task>> _cachedNotasPorDia = {};
  String _cachedNotasWindowKey = '';

  void _actualizarIndices(
    Map<DateTime, List<CuadranteDay>> cuadranteMap,
    List<Task> notas,
    DateTime windowStart,
    DateTime windowEnd,
  ) {
    if (!identical(_cachedCuadranteSource, cuadranteMap)) {
      final turnosPorDia = <DateTime, List<CuadranteDay>>{};

      for (final entry in cuadranteMap.entries) {
        final fecha = DateTime(entry.key.year, entry.key.month, entry.key.day);
        turnosPorDia.putIfAbsent(fecha, () => <CuadranteDay>[]);
        turnosPorDia[fecha]!.addAll(entry.value);
      }

      _cachedCuadranteSource = cuadranteMap;
      _cachedTurnosPorDia = turnosPorDia;
    }

    final windowKey =
        '${windowStart.toIso8601String()}/${windowEnd.toIso8601String()}';
    if (!identical(_cachedNotasSource, notas) ||
        _cachedNotasWindowKey != windowKey) {
      final notasPorDia = <DateTime, List<Task>>{};

      // Incluye las ocurrencias de notas recurrentes dentro de la ventana.
      for (final ocurrencia in RecurrenceService.expandAll(
        notas,
        windowStart,
        windowEnd,
      )) {
        final timestamp = ocurrencia.startTimeMilliseconds;
        if (timestamp == null) continue;
        final fecha = DateTime.fromMillisecondsSinceEpoch(timestamp);
        final dia = DateTime(fecha.year, fecha.month, fecha.day);
        notasPorDia.putIfAbsent(dia, () => <Task>[]);
        notasPorDia[dia]!.add(ocurrencia);
      }

      _cachedNotasSource = notas;
      _cachedNotasWindowKey = windowKey;
      _cachedNotasPorDia = notasPorDia;
    }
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
        ? focused.add(Duration(days: 7 * delta))
        : DateTime(focused.year, focused.month + delta, 1);

    if (nextPage.isBefore(DateTime(2000, 1, 1)) ||
        nextPage.isAfter(DateTime(2050, 12, 31))) {
      return;
    }

    final currentPage = pageController.page;
    if (currentPage == null) return;

    pageController.animateToPage(
      currentPage.round() + delta,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
    );
  }

  // Future<Map<DateTime, List<CuadranteDay>>> getCuadrante() async {
  //   calendarController.cuadrante.value =
  //       await CalendarioDB.db.getCuadranteList();
  //
  //   setState(() {
  //     calendarController.cuadranteMap.clear();
  //     for (CuadranteDay turno in calendarController.cuadrante) {
  //       calendarController.cuadranteMap
  //           .putIfAbsent(turno.dateTime!, () => <CuadranteDay>[]);
  //       List<CuadranteDay>? turnoData =
  //           calendarController.cuadranteMap[turno.dateTime];
  //       turnoData!.add(turno);
  //       calendarController.cuadranteMap.update(turno.dateTime!, (data) {
  //         return turnoData;
  //       });
  //     }
  //     calendarController.isReady.value = true;
  //   });
  //   return calendarController.cuadranteMap;
  // }

  void _onHorizontalSwipeUpdate(DragUpdateDetails details) {
    if (_horizontalPageChangeTriggered) return;

    _horizontalDragDistance += details.delta.dx;
    if (_horizontalDragDistance.abs() < 10) return;

    final pageController = _calendarPageController;
    if (pageController == null || !pageController.hasClients) return;

    final delta = _horizontalDragDistance < 0 ? 1 : -1;
    final focused = ref.read(focusedMonthProvider);
    final mode = ref.read(calendarViewModeProvider);
    final nextPage = mode == CalendarViewMode.week
        ? focused.add(Duration(days: 7 * delta))
        : DateTime(focused.year, focused.month + delta, 1);

    if (nextPage.isBefore(DateTime(2000, 1, 1)) ||
        nextPage.isAfter(DateTime(2050, 12, 31))) {
      _horizontalPageChangeTriggered = true;
      return;
    }

    final currentPage = pageController.page;
    if (currentPage == null) return;

    // Solo se inicia un cambio por gesto.
    _horizontalPageChangeTriggered = true;

    pageController.animateToPage(
      currentPage.round() + delta,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
    );
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final cuadranteMap = ref.watch(cuadranteMapProvider);
    final spaces = ref.watch(activeSpacesProvider);
    final allNotes = ref.watch(notasProvider);
    final notas = spaces?.hiddenLegacy == null
        ? allNotes
        : allNotes
              .where((n) => spaces!.showNote(n.syncKey, n.syncRevision))
              .toList();
    final DateTime selectedDay =
        ref.watch(selectedDayProvider) ?? ref.watch(focusedMonthProvider);
    final viewMode = ref.watch(calendarViewModeProvider);

    final focusedMonth = ref.watch(focusedMonthProvider);
    final expandedWindowStart = DateTime(
      focusedMonth.year,
      focusedMonth.month - 1,
      1,
    );
    final expandedWindowEnd = DateTime(
      focusedMonth.year,
      focusedMonth.month + 2,
      1,
    );

    // Recalcular los índices solo cuando Riverpod publica nuevos datos.
    _actualizarIndices(
      cuadranteMap,
      notas,
      expandedWindowStart,
      expandedWindowEnd,
    );
    final hidden = spaces?.hiddenLegacy;
    final cloud = ref.watch(cloudEventsProvider);
    final turnosPorDia = mergeCalendarDays(_cachedTurnosPorDia, cloud, hidden);
    final notasPorDia = _cachedNotasPorDia;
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
        onVerticalDragEnd: _onVerticalSwipeEnd,
        onHorizontalDragStart: (_) {
          _horizontalDragDistance = 0;
          _horizontalPageChangeTriggered = false;
        },
        onHorizontalDragUpdate: _onHorizontalSwipeUpdate,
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
                child: TableCalendar(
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
                    return notasPorDia[fecha]?.isNotEmpty ?? false;
                  },
                  firstDay: DateTime(2000),
                  lastDay: DateTime(2050),
                  focusedDay: ref.watch(focusedMonthProvider),
                  calendarFormat: viewMode == CalendarViewMode.week
                      ? CalendarFormat.week
                      : CalendarFormat.month,
                  // calendarFormat: controller.calendarFormat,
                  eventLoader: (day) {
                    final fecha = DateTime(day.year, day.month, day.day);
                    return turnosPorDia[fecha] ?? const <CuadranteDay>[];
                  },
                  startingDayOfWeek: StartingDayOfWeek.monday,
                  // El gesto vertical personalizado cambia de mes, no de formato.
                  availableGestures: AvailableGestures.none,
                  // selectedDayPredicate: (day) {
                  //   return isSameDay(calendarController.selectedDayRx.value, day);
                  // },
                  selectedDayPredicate: (day) => isSameDay(selectedDay, day),

                  onDaySelected: (selectedDay, focusedDay) {
                    widget.onDaySelected?.call(selectedDay, focusedDay);
                    widget.onDayTap?.call(
                      selectedDay,
                      focusedDay,
                      _lastTapPosition,
                    );
                  },
                  // onFormatChanged: (format) {
                  //   if (controller.calendarFormat != format) {
                  //     controller.changeCalendarFormat(format);
                  //   }
                  // },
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
                          getTurnosOfDayFromMap(
                            focusedDay,
                            ref.read(cuadranteMapProvider),
                          ),
                        );
                  },
                  calendarBuilders: _calendarBuilders(
                    notasPorDia,
                    selectedDay,
                    festivosPorDia,
                    focusedMonth,
                    viewMode,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static const _outsideOpacity = .38;

  bool _isOutsideMonth(
    DateTime day,
    DateTime focusedMonth,
    CalendarViewMode mode,
  ) =>
      mode == CalendarViewMode.month &&
      !DateUtils.isSameMonth(day, focusedMonth);

  Widget _regularDay(DateTime day, Map<DateTime, List<String>> festivosPorDia) {
    final holiday =
        festivosPorDia[DateUtils.dateOnly(day)]?.isNotEmpty ?? false;
    return Container(
      alignment: Alignment.topCenter,
      padding: EdgeInsets.symmetric(vertical: 1.h),
      decoration: BoxDecoration(
        color: MyColors.cellColor,
        border: Border.all(
          width: .7.w,
          color: MyColors.borderCellColor.withAlpha(150),
        ),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        day.day.toString(),
        style: CustomTextStyle.numberCalendar.copyWith(
          color: holiday ? const Color(0xFFD32F2F) : MyColors.cellTextColor,
        ),
      ),
    );
  }

  CalendarBuilders<CuadranteDay> _calendarBuilders(
    Map<DateTime, List<Task>> notasPorDia,
    DateTime selectedDay,
    Map<DateTime, List<String>> festivosPorDia,
    DateTime focusedMonth,
    CalendarViewMode viewMode,
  ) => CalendarBuilders<CuadranteDay>(
    // Atenuar también los días con notas, el día de hoy y la selección.
    prioritizedBuilder: (context, day, _) =>
        _isOutsideMonth(day, focusedMonth, viewMode)
        ? Opacity(
            opacity: _outsideOpacity,
            child: _regularDay(day, festivosPorDia),
          )
        : null,

    /// =       markerBuilder:          =======================================
    markerBuilder: (context, day, List<CuadranteDay> events) {
      final fecha = DateTime(day.year, day.month, day.day);
      final notasDelDia = notasPorDia[fecha] ?? const <Task>[];
      final eventosVisibles = events.take(2).toList();
      final notasVisibles = notasDelDia.take(1).toList();
      final elementosOcultos =
          events.length +
          notasDelDia.length -
          eventosVisibles.length -
          notasVisibles.length;
      final markers = Container(
        alignment: Alignment.topCenter,
        margin: EdgeInsets.only(top: 23.h),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sin punto de festivo: el día festivo se reconoce por el
              // número en rojo (y el nombre al abrir el popup del día).
              ...eventosVisibles.map(
                (turno) => Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: 0.5.h,
                    horizontal: 3.w,
                  ),
                  child: Builder(
                    builder: (context) {
                      final turnoColor = HexColor(turno.color ?? '607D8B');
                      final textoColor = turnoColor.computeLuminance() > .52
                          ? Colors.black87
                          : Colors.white;
                      final bordeColor = turnoColor.computeLuminance() > .86
                          ? Theme.of(context).colorScheme.outline
                          : turnoColor;
                      return Container(
                        height: 13.h,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: turnoColor.withValues(alpha: .30),
                          border: Border.all(
                            color: bordeColor.withValues(alpha: .95),
                            width: .8,
                          ),
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        padding: EdgeInsets.symmetric(horizontal: 2.w),
                        child: Text(
                          (turno.title ?? '').toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            height: 1.2.h,
                            fontSize: 9.sp,
                            color: textoColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              SizedBox(height: 1.h),
              ...notasVisibles.map(
                (nota) => Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: 0.5.h,
                    horizontal: 1.w,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: MyColors.menuCardBackground,
                      // color: primaryColorTransparente,
                      // border: Border.all(
                      //     color: primaryColorTransparente, width: 1.h),
                      borderRadius: BorderRadius.circular(3.r),
                    ),
                    height: 13.h,
                    child: Align(
                      alignment: Alignment.center,
                      child: Text(
                        (nota.title ?? 'Nota').toUpperCase(),
                        maxLines: 1,
                        style: TextStyle(
                          height: 1.h,
                          fontSize: 9.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (elementosOcultos > 0)
                Padding(
                  padding: EdgeInsets.only(top: 0.5.h),
                  child: Container(
                    height: 12.h,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                    child: Text(
                      '+$elementosOcultos',
                      style: TextStyle(
                        fontSize: 8.sp,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      return _isOutsideMonth(day, focusedMonth, viewMode)
          ? Opacity(opacity: _outsideOpacity, child: markers)
          : markers;
    },

    ///==      holidayBuilder:         ========================================
    holidayBuilder: (context, day, focusedDay) {
      final isSelected = isSameDay(day, selectedDay);
      final esFestivo =
          (festivosPorDia[DateTime(day.year, day.month, day.day)]?.isNotEmpty ??
          false);
      return Padding(
        padding: EdgeInsets.all(0.h),
        child: Container(
          width: double.maxFinite,
          height: double.maxFinite,
          decoration: BoxDecoration(
            color: isSelected
                ? primaryColor.withValues(alpha: .20)
                : MyColors.cellColor,
            border: Border.all(
              width: isSelected ? 2.w : 0.7.w,
              color: isSelected
                  ? primaryColor
                  : MyColors.borderCellColor.withAlpha(150),
            ),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 1.h),
            child: Column(
              children: [
                Text(
                  day.day.toString(),
                  style: CustomTextStyle.numberCalendar.copyWith(
                    color: isSelected
                        ? primaryColor
                        : esFestivo
                        ? const Color(0xFFD32F2F)
                        : MyColors.cellTextColor,
                    fontWeight: isSelected ? FontWeight.w900 : FontWeight.w500,
                    fontSize: isSelected ? 16.sp : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },

    defaultBuilder: (context, day, focusedDay) =>
        _regularDay(day, festivosPorDia),
    outsideBuilder: (context, day, focusedDay) =>
        _regularDay(day, festivosPorDia),

    ///==      selectedBuilder:         ========================================
    selectedBuilder: (context, day, focusedDay) {
      final esFestivo =
          (festivosPorDia[DateTime(day.year, day.month, day.day)]?.isNotEmpty ??
          false);
      return Padding(
        padding: EdgeInsets.all(0.h),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primaryColor.withValues(alpha: .20),
            border: Border.all(color: primaryColor, width: 2.w),
            borderRadius: BorderRadius.circular(8.r),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withValues(alpha: .12),
                blurRadius: 5.r,
                spreadRadius: 1.r,
              ),
            ],
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: Text(
              day.day.toString(),
              style: CustomTextStyle.numberCalendar.copyWith(
                fontSize: 16.sp,
                fontWeight: FontWeight.w900,
                color: esFestivo ? const Color(0xFFD32F2F) : primaryColor,
              ),
            ),
          ),
        ),
      );
    },

    ///==      todayBuilder:         ========================================
    todayBuilder: (context, day, events) {
      final esFestivo =
          (festivosPorDia[DateTime(day.year, day.month, day.day)]?.isNotEmpty ??
          false);
      return Padding(
        padding: EdgeInsets.all(0.h),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: primaryColor.withAlpha(28),
            // backgroundBlendMode: dayType == 'outside' ? BlendMode.modulate :  BlendMode.darken,
            border: Border.all(color: primaryColor, width: 1.w),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: Text(
              day.day.toString(),
              // textWidthBasis: TextWidthBasis.longestLine,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                // fontFamily: 'FiraCode',
                color: esFestivo ? const Color(0xFFD32F2F) : primaryColor,
              ),
            ),
          ),
        ),
      );
    },

    ///==      dowBuilder:         ========================================
    dowBuilder: (context, day) {
      final text = DateFormat.E('es').format(day);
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
  );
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
    final d = DateTime.parse(e.day);
    if (hidden == null && identical(result[d], local[d])) {
      result[d] = [...?local[d]];
    }
    (result[d] ??= []).add(
      CuadranteDay(
        dateTime: d,
        title: e.title,
        color: e.calendar['color'],
        cuadranteName: e.calendar['name'],
      ),
    );
  }
  return result;
}
