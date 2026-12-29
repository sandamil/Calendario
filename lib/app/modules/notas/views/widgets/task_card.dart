import 'package:calendario2/app/components/toast.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/notas/services/recurrence_service.dart';
import 'package:calendario2/app/modules/notas/widgets/location_picker_sheet.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:calendario2/config/util/date_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

class TaskCard extends ConsumerWidget {
  const TaskCard({
    required this.noteData,
    required this.onTapAction,
    required this.routeToNotas,
    this.focusedDay,
    this.selectedDay,
    super.key,
  });
  final Task noteData;
  final Function(Task noteData) onTapAction;
  final bool routeToNotas;
  final DateTime? selectedDay;
  final DateTime? focusedDay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriasPorNombre = {
      for (final c in ref.watch(notasListProvider).categorias)
        c.nombre: c.color,
    };
    final theme = Theme.of(context);
    final text = theme.colorScheme.onSurface;
    final start = DateTime.fromMillisecondsSinceEpoch(
      noteData.startTimeMilliseconds ?? DateTime.now().millisecondsSinceEpoch,
    );
    final end = DateTime.fromMillisecondsSinceEpoch(
      noteData.endTimeMilliseconds ??
          noteData.startTimeMilliseconds ??
          DateTime.now().millisecondsSinceEpoch,
    );
    final accent = noteData.isImportant == true
        ? Colors.deepOrange
        : primaryColor;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 5.h),
      child: Slidable(
        key: ValueKey('note-${noteData.id}'),
        endActionPane: ActionPane(
          motion: const DrawerMotion(),
          extentRatio: .42,
          children: [
            SlidableAction(
              label: 'Compartir',
              icon: Icons.share_rounded,
              backgroundColor: primaryColor,
              foregroundColor: Colors.black,
              borderRadius: BorderRadius.circular(16.r),
              onPressed: (_) => SharePlus.instance.share(
                ShareParams(
                  text:
                      'Título: ${noteData.title}\nNota: ${noteData.notes}\nInicio: ${start.formatDateTime24H} h.  ${start.formatDateYMMMd}\nFin: ${end.formatDateTime24H} h.  ${end.formatDateYMMMd}',
                ),
              ),
            ),
            SlidableAction(
              label: 'Eliminar',
              icon: Icons.delete_outline_rounded,
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              onPressed: (_) => _confirmDelete(context, ref),
            ),
          ],
        ),
        child: Material(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(20.r),
          child: InkWell(
            onTap: () => onTapAction(noteData),
            borderRadius: BorderRadius.circular(20.r),
            child: Container(
              padding: EdgeInsets.all(13.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20.r),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: .42,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: theme.shadowColor.withValues(alpha: .035),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 43.w,
                    height: 43.w,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: Icon(
                      noteData.isImportant == true
                          ? Icons.star_rounded
                          : Icons.sticky_note_2_outlined,
                      color: accent,
                      size: 22.sp,
                    ),
                  ),
                  SizedBox(width: 11.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (noteData.title ?? '').trim().isEmpty
                              ? 'Nota sin título'
                              : noteData.title!.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w800,
                            color: noteData.isCompleted
                                ? text.withValues(alpha: .45)
                                : text,
                            decoration: noteData.isCompleted
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                          ),
                        ),
                        if ((noteData.notes ?? '').trim().isNotEmpty) ...[
                          SizedBox(height: 4.h),
                          Text(
                            noteData.notes!.trim().split('\n').first,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.sp,
                              height: 1.3,
                              color: text.withValues(alpha: .65),
                            ),
                          ),
                        ],
                        SizedBox(height: 8.h),
                        Wrap(
                          spacing: 10.w,
                          runSpacing: 4.h,
                          children: [
                            _NoteMeta(
                              icon: Icons.calendar_today_rounded,
                              text: DateFormat('dd/MM/yyyy').format(start),
                            ),
                            _NoteMeta(
                              icon: Icons.schedule_rounded,
                              text: DateFormat('HH:mm').format(start),
                            ),
                            if (noteData.isAlarmaCreated == true)
                              const _NoteMeta(
                                icon: Icons.notifications_active_outlined,
                                text: 'Recordatorio',
                              ),
                            if (noteData.recurrence.isNotEmpty)
                              _NoteMeta(
                                icon: Icons.repeat,
                                text: RecurrenceService.labelFor(
                                  noteData.recurrence,
                                ),
                              ),
                          ],
                        ),
                        // Ubicación en su propia fila a ancho completo:
                        // dentro del Wrap el espacio restante en la línea
                        // puede ser menor que el icono y desbordar.
                        if ((noteData.site ?? '').trim().isNotEmpty) ...[
                          SizedBox(height: 4.h),
                          GestureDetector(
                            onTap: () => showNavigationOptions(
                              context,
                              text: noteData.site,
                              latitude: noteData.latitude,
                              longitude: noteData.longitude,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 13.sp,
                                  color: text.withValues(alpha: .58),
                                ),
                                SizedBox(width: 4.w),
                                Flexible(
                                  child: Text(
                                    noteData.site!.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    softWrap: false,
                                    style: TextStyle(
                                      fontSize: 11.sp,
                                      color: text.withValues(alpha: .58),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (noteData.categorias.isNotEmpty) ...[
                          SizedBox(height: 5.h),
                          Wrap(
                            spacing: 6.w,
                            runSpacing: 4.h,
                            children: [
                              for (final nombre in noteData.categorias)
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 7.w,
                                    vertical: 2.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Color(
                                      categoriasPorNombre[nombre] ?? 0xFF607D8B,
                                    ).withValues(alpha: .16),
                                    borderRadius: BorderRadius.circular(999.r),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 7.w,
                                        height: 7.w,
                                        decoration: BoxDecoration(
                                          color: Color(
                                            categoriasPorNombre[nombre] ??
                                                0xFF607D8B,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      SizedBox(width: 4.w),
                                      Text(
                                        nombre,
                                        style: TextStyle(
                                          fontSize: 10.sp,
                                          fontWeight: FontWeight.w600,
                                          color: text.withValues(alpha: .75),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: 3.w),
                  IconButton(
                    icon: Icon(
                      noteData.isCompleted
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked,
                      color: noteData.isCompleted
                          ? Colors.green.shade600
                          : text.withValues(alpha: .45),
                      size: 22.sp,
                    ),
                    tooltip: noteData.isCompleted
                        ? 'Marcar como pendiente'
                        : 'Marcar como completada',
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(
                      minWidth: 44.w,
                      minHeight: 44.w,
                    ),
                    onPressed: () async {
                      try {
                        await ref
                            .read(notasListProvider.notifier)
                            .toggleCompletada(noteData);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'No se pudo marcar como completada',
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: text.withValues(alpha: .42),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22.r),
        ),
        title: const Text('Eliminar nota'),
        content: const Text(
          'Se moverá a la papelera de esta cuenta en el dispositivo. Si está sincronizada, se eliminará también del calendario compartido.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final id = noteData.id;
    if (id == null) {
      Toast.toast(context, msg: 'No se puede eliminar una nota sin ID.');
      return;
    }
    try {
      await ref
          .read(notasListProvider.notifier)
          .eliminarNota(id, expectedKey: noteData.syncKey);
    } catch (_) {
      if (context.mounted) {
        Toast.toast(
          context,
          msg: 'No se pudo mover la nota. Actualiza la lista e inténtalo de nuevo.',
        );
      }
      return;
    }
    if (!context.mounted) return;
    if (routeToNotas) context.go('/notas');
    Toast.toast(context, msg: 'Nota en la papelera');
  }
}

class _NoteMeta extends StatelessWidget {
  const _NoteMeta({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface
        .withValues(alpha: .58);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.sp, color: color),
        SizedBox(width: 4.w),
        // Flexible + elipsis: sin esto, textos largos (ubicaciones)
        // desbordan la tarjeta con un RenderFlex overflow.
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            style: TextStyle(fontSize: 11.sp, color: color),
          ),
        ),
      ],
    );
  }
}
