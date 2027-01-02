import 'package:calendario2/app/components/calendar_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../sync/views/spaces_view.dart';

import 'calendar_entry_sheet.dart';

import 'package:material_ui/material_ui.dart';

import '../../../../components/ad_banner_slot.dart';

import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'turnos_notas_on_home_dialog.dart';

class CalendarDaySheet extends ConsumerWidget {
  const CalendarDaySheet({
    required this.selectedDate,
    required this.arrowX,
    required this.pointerOnTop,
    this.festivoNombres = const [],
    super.key,
  });

  final DateTime selectedDate;
  final double arrowX;
  final bool pointerOnTop;

  /// Nombres de festividad del día (vacío si no es festivo).
  final List<String> festivoNombres;

  String _weekday(DateTime date) {
    const days = <String>[
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    return days[date.weekday - 1];
  }

  String _month(DateTime date) {
    const months = <String>[
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    return months[date.month - 1];
  }

  Future<void> _openAddShift(BuildContext context) =>
      openCalendarEntry(context, selectedDate, note: false, closeDay: true);
  Future<void> _openAddNote(BuildContext context) =>
      openCalendarEntry(context, selectedDate, note: true, closeDay: true);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    const pointerHeight = 10.0;
    return CalendarEntrance(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(
              top: widgetPointerTop(pointerOnTop, pointerHeight),
              bottom: widgetPointerTop(!pointerOnTop, pointerHeight),
            ),
            child: SizedBox(
              width: double.infinity,
              child: Material(
                color: CalendarSurfaces.panel(
                  theme.brightness == Brightness.dark,
                ),
                elevation: 4,
                shadowColor: Colors.black.withValues(alpha: .25),
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(18),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 390.w,
                    maxHeight: MediaQuery.sizeOf(context).height * .68,
                  ),
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(14.w, 10.h, 14.w, 14.h),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42.w,
                                height: 42.w,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary
                                      .withValues(alpha: .11),
                                  borderRadius: BorderRadius.circular(13.r),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${selectedDate.day}',
                                  style: TextStyle(
                                    fontSize: 18.sp,
                                    fontWeight: FontWeight.w800,
                                    color: festivoNombres.isNotEmpty
                                        ? const Color(0xFFD32F2F)
                                        : Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              ),
                              SizedBox(width: 11.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${selectedDate.day} de ${_month(selectedDate)}',
                                      style: TextStyle(
                                        fontSize: 20.sp,
                                        fontWeight: FontWeight.w700,
                                        color: onSurface,
                                      ),
                                    ),
                                    SizedBox(height: 1.h),
                                    Text(
                                      '${_weekday(selectedDate)} · ${selectedDate.year}',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: onSurface.withValues(alpha: .58),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(Icons.close_rounded),
                                tooltip: 'Cerrar',
                              ),
                            ],
                          ),
                          if (festivoNombres.isNotEmpty) ...[
                            SizedBox(height: 8.h),
                            Row(
                              children: [
                                const Icon(
                                  Icons.event_rounded,
                                  size: 16,
                                  color: Color(0xFFD32F2F),
                                ),
                                SizedBox(width: 6.w),
                                Expanded(
                                  child: Text(
                                    festivoNombres.join(' · '),
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFD32F2F),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          SizedBox(height: 9.h),
                          SpaceDay(selectedDate),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14.r),
                            child: const TurnosNotasOnHomeDialog(),
                          ),
                          SizedBox(height: 10.h),
                          Row(
                            children: [
                              Expanded(
                                child: _ActionTile(
                                  icon: Icons.add_rounded,
                                  title: 'Añadir turno',
                                  onTap: () => _openAddShift(context),
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: _ActionTile(
                                  icon: Icons.note_add_outlined,
                                  title: 'Añadir nota',
                                  onTap: () => _openAddNote(context),
                                ),
                              ),
                            ],
                          ),
                          const AdBannerSlot(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: arrowX - 11.w,
            top: pointerOnTop ? 0 : null,
            bottom: pointerOnTop ? null : 0,
            child: CustomPaint(
              size: Size(22.w, pointerHeight.h),
              painter: _BubblePointerPainter(
                color: CalendarSurfaces.panel(
                  theme.brightness == Brightness.dark,
                ),
                pointDown: !pointerOnTop,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

double widgetPointerTop(bool include, double height) => include ? height.h : 0;

class _BubblePointerPainter extends CustomPainter {
  const _BubblePointerPainter({required this.color, required this.pointDown});

  final Color color;
  final bool pointDown;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointDown) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close();
    } else {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width / 2, 0)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _BubblePointerPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointDown != pointDown;
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: .65),
      borderRadius: BorderRadius.circular(14.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(14.r),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 8.w),
          child: Column(
            children: [
              Icon(
                icon,
                color: Theme.of(context).colorScheme.primary,
                size: 24.sp,
              ),
              SizedBox(height: 5.h),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
