import 'package:calendario2/app/components/calendar_menu.dart';
import 'package:calendario2/config/theme/calendar_surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:calendario2/app/controllers/ads_provider.dart';
import 'package:calendario2/app/data/model/turno_type.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../home/providers/calendar_providers.dart';

class TurnoView extends ConsumerWidget {
  const TurnoView({super.key});
  void _volverInicio(BuildContext context, WidgetRef ref) {
    ref.read(adsProvider.notifier).ensureHomeBanner();
    context.go('/home');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final turnosAsync = ref.watch(turnoTypesProvider);
    final theme = Theme.of(context);
    final text = theme.colorScheme.onSurface;
    final dark = theme.brightness == Brightness.dark;
    final background = CalendarSurfaces.background(dark);
    final surface = CalendarSurfaces.panel(dark);
    return PopScope(
      canPop: !(!kIsWeb && defaultTargetPlatform == TargetPlatform.android),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop &&
            !kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android) {
          _volverInicio(context, ref);
        }
      },
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          centerTitle: true,
          backgroundColor: background,
          surfaceTintColor: Colors.transparent,
          actions: [
            if (turnosAsync.value?.isNotEmpty == true)
              IconButton(
                tooltip: 'Crear turno',
                icon: const Icon(Icons.add_rounded),
                color: text,
                onPressed: () => context.push('/add-turno'),
              ),
          ],
          leading: IconButton(
            tooltip: 'Volver al calendario',
            icon: Icon(Icons.arrow_back_rounded, color: text, size: 25.sp),
            onPressed: () => _volverInicio(context, ref),
          ),
          title: Text('Tipos de turno', style: CalendarSurfaces.title(text)),
        ),
        body: turnosAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: EdgeInsets.all(24.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 42.sp,
                    color: text.withValues(alpha: .45),
                  ),
                  SizedBox(height: 10.h),
                  const Text(
                    'No se pudieron cargar los tipos de turno.',
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 8.h),
                  FilledButton.tonal(
                    onPressed: () => ref.invalidate(turnoTypesProvider),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          ),
          data: (turnos) {
            if (turnos.isEmpty) {
              return Center(
                child: Padding(
                  padding: EdgeInsets.all(28.w),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.work_history_outlined,
                        size: 52.sp,
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: .75),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'Todavía no tienes tipos de turno',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w800,
                          color: text,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        'Crea tus horarios habituales para añadirlos después al calendario.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: text.withValues(alpha: .62),
                        ),
                      ),
                      SizedBox(height: 16.h),
                      FilledButton.icon(
                        onPressed: () => context.push('/add-turno'),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Crear turno'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return SafeArea(
              top: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: turnos.length + 1,
                    itemBuilder: (_, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(6, 0, 6, 9),
                          child: Text(
                            turnos.length == 1
                                ? '1 tipo de turno'
                                : '${turnos.length} tipos de turno',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: text.withValues(alpha: .70),
                            ),
                          ),
                        );
                      }
                      final turno = turnos[index - 1];
                      final radius = const Radius.circular(16);
                      return Material(
                        color: surface,
                        clipBehavior: Clip.antiAlias,
                        borderRadius: BorderRadius.vertical(
                          top: index == 1 ? radius : Radius.zero,
                          bottom: index == turnos.length ? radius : Radius.zero,
                        ),
                        child: Column(
                          children: [
                            if (index > 1)
                              Divider(
                                height: 1,
                                thickness: .6,
                                indent: 68,
                                color: text.withValues(alpha: .12),
                              ),
                            _ShiftRow(
                              turno: turno,
                              onDelete: () async {
                                final confirmed = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text(
                                      '¿Eliminar tipo de turno?',
                                    ),
                                    content: Text(
                                      'Se eliminará «${_name(turno)}» de tus tipos de turno.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('Cancelar'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: Text(
                                          'Eliminar',
                                          style: TextStyle(
                                            color: theme.colorScheme.error,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true || !context.mounted) {
                                  return;
                                }
                                final id = turno.id;
                                if (id == null) return;
                                final notifier = ref.read(
                                  turnoTypesProvider.notifier,
                                );
                                await notifier.deleteById(id);
                                if (!context.mounted) return;
                                final result = ref.read(turnoTypesProvider);
                                if (result.hasError) {
                                  final error = result.error;
                                  await notifier.reload();
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'No se pudo eliminar el tipo de turno: $error',
                                      ),
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

String _name(TurnoType t) {
  final description = t.description?.trim() ?? '';
  return description.isNotEmpty
      ? description
      : (t.title?.trim().isNotEmpty == true ? t.title!.trim() : 'Turno');
}

class _ShiftRow extends StatelessWidget {
  const _ShiftRow({required this.turno, required this.onDelete});
  final TurnoType turno;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).colorScheme.onSurface;
    final muted = text.withValues(alpha: .70);
    final hex = (turno.color ?? '').replaceFirst('#', '').trim();
    final color = Color(
      int.tryParse(hex.length == 6 ? 'ff$hex' : hex, radix: 16) ?? 0xff607d8b,
    );
    final code = turno.title?.trim().toUpperCase() ?? '';
    final start = turno.startHour?.trim() ?? '',
        end = turno.endHour?.trim() ?? '';
    final hours = start.isEmpty && end.isEmpty
        ? 'Sin horario'
        : '${start.isEmpty ? '–' : start} – ${end.isEmpty ? '–' : end}';
    void edit() => context.push('/edit-turno', extra: turno);
    return InkWell(
      onTap: edit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 2, 10),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: text.withValues(alpha: .1)),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  code.isEmpty ? '–' : code,
                  maxLines: 1,
                  style: TextStyle(
                    color: color.computeLuminance() > .18
                        ? Colors.black
                        : Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _name(turno),
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(hours, style: TextStyle(color: muted, fontSize: 13)),
                      if (turno.reminderEnabled)
                        Tooltip(
                          message: 'Aviso activo',
                          child: Icon(
                            Icons.notifications_active_outlined,
                            size: 16,
                            color: muted,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Opciones de turno',
              icon: Icon(Icons.more_horiz_rounded, color: muted),
              onSelected: (action) {
                if (action == 'edit') {
                  edit();
                } else {
                  onDelete();
                }
              },
              itemBuilder: (_) => [
                calendarOption('edit', 'Editar turno', Icons.edit_outlined),
                if (turno.id != null)
                  calendarOption(
                    'delete',
                    'Eliminar turno',
                    Icons.delete_outline_rounded,
                    destructive: true,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
