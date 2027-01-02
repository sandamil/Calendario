import 'calendar_shift_editor_sheet.dart';
import '../../../../data/model/cuadrante_day.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../../config/util/hex_color.dart';
import '../../../../data/model/turno_type.dart';
import '../../providers/calendar_providers.dart';

class AddTurnostoCalendar extends ConsumerWidget {
  const AddTurnostoCalendar({
    required this.selected,
    required this.onSelected,
    super.key,
  });
  final TurnoType? selected;
  final ValueChanged<TurnoType> onSelected;

  Future<void> customize(BuildContext context) async {
    final t = selected;
    final draft = await showModalBottomSheet<CuadranteDay>(
      enableDrag: false,
      showDragHandle: false,
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CalendarShiftEditorSheet(
        draft: true,
        shift: CuadranteDay(
          title: t?.title,
          description: t?.description,
          color: t?.color,
          startHour: t?.startHour,
          endHour: t?.endHour,
        ),
      ),
    );
    if (draft != null && context.mounted) {
      onSelected(
        TurnoType(
          title: draft.title,
          description: draft.description,
          color: draft.color,
          startHour: draft.startHour,
          endHour: draft.endHour,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final turnosAsync = ref.watch(turnoTypesProvider);
    final textColor = theme.colorScheme.onSurface;

    return Padding(
      padding: EdgeInsets.fromLTRB(0, 0, 0, 8.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Elige un tipo de turno',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            'Selecciona uno y pulsa «Añadir» para confirmar.',
            style: TextStyle(
              fontSize: 12.sp,
              color: textColor.withValues(alpha: .58),
            ),
          ),
          SizedBox(height: 12.h),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 270.h),
            child: turnosAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (error, stackTrace) => Container(
                width: double.infinity,
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: .5,
                  ),
                  borderRadius: BorderRadius.circular(14.r),
                ),
                child: Column(
                  children: [
                    const Text('No se pudieron cargar los tipos de turno.'),
                    TextButton(
                      onPressed: () => ref.invalidate(turnoTypesProvider),
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
              data: (turnos) {
                if (turnos.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: .5),
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: const Text(
                      'Puedes definir el turno de este día o crear un tipo para reutilizarlo.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  itemCount: turnos.length,
                  separatorBuilder: (_, _) => SizedBox(height: 7.h),
                  itemBuilder: (context, index) {
                    final turno = turnos[index];
                    final chosen =
                        selected != null &&
                        (identical(selected, turno) ||
                            selected!.id != null && selected!.id == turno.id);
                    final color = HexColor(turno.color ?? '#607D8B');
                    final foreground = color.computeLuminance() > .52
                        ? Colors.black87
                        : Colors.white;

                    return Semantics(
                      selected: chosen,
                      button: true,
                      child: Material(
                        color: color.withValues(alpha: chosen ? .26 : .1),
                        borderRadius: BorderRadius.circular(14.r),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14.r),
                          onTap: () => onSelected(turno),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 10.h,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42.w,
                                  height: 42.w,
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    (turno.title ?? '').toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: foreground,
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 11.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        turno.description ?? 'Turno',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w700,
                                          color: textColor,
                                        ),
                                      ),
                                      SizedBox(height: 4.h),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.schedule_rounded,
                                            size: 13.sp,
                                            color: textColor.withValues(
                                              alpha: .6,
                                            ),
                                          ),
                                          SizedBox(width: 4.w),
                                          Text(
                                            '${turno.startHour ?? '--:--'} – ${turno.endHour ?? '--:--'}',
                                            style: TextStyle(
                                              fontSize: 12.sp,
                                              color: textColor.withValues(
                                                alpha: .68,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  chosen
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked,
                                  color: Theme.of(context).colorScheme.primary,
                                  size: 23.sp,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (selected != null && selected!.id == null)
            ListTile(
              leading: const Icon(Icons.check_circle),
              title: Text(selected!.description ?? ''),
              subtitle: Text('${selected!.startHour} – ${selected!.endHour}'),
              onTap: () => customize(context),
            ),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              icon: const Icon(Icons.edit_calendar_outlined),
              label: Text(
                selected == null
                    ? 'Definir solo para este día'
                    : 'Personalizar para este día',
              ),
              onPressed: () => customize(context),
            ),
          ),
          SizedBox(height: 6.h),
          SizedBox(
            width: double.infinity,
            height: 48.h,
            child: OutlinedButton.icon(
              onPressed: () => context.push('/add-turno'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Crear tipo de turno'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.primary,
                side: BorderSide(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: .55),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14.r),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
