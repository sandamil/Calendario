import 'package:calendario2/app/components/calendar_page.dart';

import '../../../notas/services/recurrence_service.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:calendario2/app/modules/notas/providers/add_nota_provider.dart';
import 'package:calendario2/app/modules/notas/widgets/recordatorio_dialog.dart';
import 'package:calendario2/app/modules/notas/widgets/location_picker_sheet.dart';
import 'package:calendario2/app/modules/notas/widgets/category_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class CalendarAddNoteSheet extends ConsumerStatefulWidget {
  const CalendarAddNoteSheet({
    required this.selectedDate,
    this.onReady,
    required this.online,
    super.key,
  });
  final VoidCallback? onReady;
  final DateTime selectedDate;
  final bool online;
  @override
  ConsumerState<CalendarAddNoteSheet> createState() =>
      CalendarAddNoteSheetState();
}

class CalendarAddNoteSheetState extends ConsumerState<CalendarAddNoteSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notifier = ref.read(addNotaProvider.notifier);
      notifier.resetForm();
      notifier.setInitialDate(widget.selectedDate);
      widget.onReady?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(addNotaProvider);
    final notifier = ref.read(addNotaProvider.notifier);
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurface;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18.w, 0, 18.w, 10.h),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CalendarCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _field(
                      controller: notifier.title,
                      label: 'Título',
                      hint: '¿Qué quieres recordar?',
                      icon: Icons.title_rounded,
                    ),
                    CalendarSurfaces.divider(color),
                    _field(
                      controller: notifier.notes,
                      label: 'Observaciones',
                      hint: 'Añade una descripción',
                      icon: Icons.notes_rounded,
                      maxLines: 4,
                    ),
                    CalendarSurfaces.divider(color),
                    _field(
                      controller: notifier.site,
                      label: 'Ubicación',
                      hint: 'Opcional',
                      icon: Icons.location_on_outlined,
                      onChanged: (_) => notifier.limpiarCoordenadas(),
                      onTrailingTap: () => pickLocationFor(
                        context,
                        initialText: notifier.site.text,
                        latitude: state.latitude,
                        longitude: state.longitude,
                        onPicked: notifier.applyUbicacion,
                      ),
                    ),

                    if (!widget.online)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                        child: CategoryChipsSelector(
                          selected: state.categorias,
                          onChanged: notifier.setCategorias,
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: 14.h),
              _sectionTitle('Fecha y hora'),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Expanded(
                    child: _choiceTile(
                      icon: Icons.calendar_today_rounded,
                      label: 'Inicio',
                      value: _dateLabel(state.startTime),
                      onTap: () => _pickStartDate(notifier, state.startTime),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _choiceTile(
                      icon: Icons.schedule_rounded,
                      label: 'Hora',
                      value: _timeLabel(state.startTime),
                      onTap: () => _pickStartTime(notifier, state.startTime),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Expanded(
                    child: _choiceTile(
                      icon: Icons.event_available_rounded,
                      label: 'Fin',
                      value: _dateLabel(state.endTime),
                      onTap: () => _pickEndDate(notifier, state.endTime),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: _choiceTile(
                      icon: Icons.schedule_rounded,
                      label: 'Hora fin',
                      value: _timeLabel(state.endTime),
                      onTap: () => _pickEndTime(notifier, state.endTime),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 14.h),
              _optionTile(
                icon: state.isImportant
                    ? Icons.flag_rounded
                    : Icons.outlined_flag,
                title: 'Importante',
                trailing: Switch.adaptive(
                  value: state.isImportant,
                  onChanged: notifier.setImportant,
                ),
                onTap: notifier.toggleImportant,
              ),
              SizedBox(height: 8.h),
              if (!widget.online) ...[
                DropdownButtonFormField<String>(
                  key: ValueKey(state.recurrence),
                  initialValue: state.recurrence,
                  isExpanded: true,
                  itemHeight: null,
                  decoration: const InputDecoration(
                    labelText: 'Repetir',
                    prefixIcon: Icon(Icons.repeat),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final option in RecurrenceService.options.entries)
                      DropdownMenuItem(
                        value: option.key,
                        child: Text(option.value),
                      ),
                  ],
                  onChanged: (rule) => notifier.setRecurrence(rule ?? ''),
                ),
                SizedBox(height: 10.h),
                _reminderTile(state, notifier),
              ],
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openReminderDialog(
    AddNotaNotifier notifier,
    AddNotaState state,
  ) async {
    final result = await showRecordatorioDialog(
      context: context,
      enabled: state.alarmaCreada,
      initialTime: state.alarmaCreada ? state.alarmTime : state.startTime,
      initialMode: state.notificationMode,
      eventDate: state.startTime,
    );
    if (!mounted || result == null) return;

    notifier.setAlarmaCreada(result.enabled);
    notifier.setNotificationMode(result.mode);
    if (result.enabled) {
      notifier.setAlarmaTime(result.time);
      notifier.setAlarmaActivadaString(
        'A las ${TimeOfDay(hour: result.time.hour, minute: result.time.minute).format(context)}',
      );
    } else {
      notifier.setAlarmaActivadaString('Sin recordatorio');
    }
  }

  Widget _reminderTile(AddNotaState state, AddNotaNotifier notifier) {
    if (kIsWeb) {
      return const ListTile(
        leading: Icon(Icons.notifications_off_outlined),
        title: Text('En la PWA, programa los avisos desde el Planificador.'),
      );
    }
    final color = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: CalendarSurfaces.panel(
        Theme.of(context).brightness == Brightness.dark,
      ),
      borderRadius: BorderRadius.circular(14.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(14.r),
        onTap: () => _openReminderDialog(notifier, state),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          child: Row(
            children: [
              Icon(
                state.notificationMode == 'alarma'
                    ? Icons.alarm_rounded
                    : Icons.notifications_outlined,
                color: CalendarSurfaces.accent(
                  Theme.of(context).brightness == Brightness.dark,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recordatorio',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      state.alarmaCreada
                          ? TimeOfDay(
                              hour: state.alarmTime.hour,
                              minute: state.alarmTime.minute,
                            ).format(context)
                          : 'Sin recordatorio',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: color.withValues(alpha: .55),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: color.withValues(alpha: .55)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
    VoidCallback? onTrailingTap,
  }) {
    final theme = Theme.of(context);
    final textColor = theme.colorScheme.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 0),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w700,
              color: textColor.withValues(alpha: .72),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: CalendarSurfaces.panel(
              Theme.of(context).brightness == Brightness.dark,
            ),
            borderRadius: BorderRadius.circular(15.r),
          ),
          child: Row(
            crossAxisAlignment: maxLines > 1
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  13.w,
                  maxLines > 1 ? 14.h : 0,
                  0,
                  0,
                ),
                child: Icon(
                  icon,
                  size: 20.sp,
                  color: CalendarSurfaces.accent(
                    Theme.of(context).brightness == Brightness.dark,
                  ).withValues(alpha: .9),
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  maxLines: maxLines,
                  minLines: maxLines > 1 ? 3 : 1,
                  textCapitalization: TextCapitalization.sentences,
                  style: TextStyle(fontSize: 14.sp, color: textColor),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: TextStyle(
                      fontSize: 13.sp,
                      color: textColor.withValues(alpha: .42),
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 0,
                      vertical: maxLines > 1 ? 12.h : 14.h,
                    ),
                  ),
                ),
              ),
              if (onTrailingTap != null)
                IconButton(
                  tooltip: 'Buscar ubicación',
                  icon: Icon(
                    Icons.location_searching,
                    color: CalendarSurfaces.accent(
                      Theme.of(context).brightness == Brightness.dark,
                    ),
                    size: 20.sp,
                  ),
                  onPressed: onTrailingTap,
                ),
              SizedBox(width: 13.w),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) => Text(
    text,
    style: TextStyle(
      fontSize: 14.sp,
      fontWeight: FontWeight.w700,
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .72),
    ),
  );
  Widget _choiceTile({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) => Material(
    color: CalendarSurfaces.panel(
      Theme.of(context).brightness == Brightness.dark,
    ),
    borderRadius: BorderRadius.circular(14.r),
    child: InkWell(
      borderRadius: BorderRadius.circular(14.r),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20.sp,
              color: CalendarSurfaces.accent(
                Theme.of(context).brightness == Brightness.dark,
              ),
            ),
            SizedBox(width: 9.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 11.sp)),
                  SizedBox(height: 2.h),
                  Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _optionTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required Widget trailing,
    required VoidCallback onTap,
  }) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Material(
      color: CalendarSurfaces.panel(
        Theme.of(context).brightness == Brightness.dark,
      ),
      borderRadius: BorderRadius.circular(14.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(14.r),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
          child: Row(
            children: [
              Icon(
                icon,
                color: CalendarSurfaces.accent(
                  Theme.of(context).brightness == Brightness.dark,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: color.withValues(alpha: .55),
                        ),
                      ),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickStartDate(
    AddNotaNotifier notifier,
    DateTime current,
  ) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (!mounted || selected == null) return;
    notifier.setStartTime(
      DateTime(
        selected.year,
        selected.month,
        selected.day,
        current.hour,
        current.minute,
      ),
    );
  }

  Future<void> _pickStartTime(
    AddNotaNotifier notifier,
    DateTime current,
  ) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (!mounted || selected == null) return;
    notifier.setStartTime(
      DateTime(
        current.year,
        current.month,
        current.day,
        selected.hour,
        selected.minute,
      ),
    );
  }

  Future<void> _pickEndDate(AddNotaNotifier notifier, DateTime current) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (!mounted || selected == null) return;
    notifier.setEndDate(selected);
  }

  Future<void> _pickEndTime(AddNotaNotifier notifier, DateTime current) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (!mounted || selected == null) return;
    notifier.setEndClock(selected);
  }

  String _dateLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  String _timeLabel(DateTime date) =>
      '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}
