import 'package:calendario2/app/components/editor_guard.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../components/calendar_cards.dart';
import '../../../../controllers/tutorial_controller.dart';
import '../../../../../config/theme/calendar_surfaces.dart';
import '../../../../../config/util/date_utils.dart';
import '../../providers/note_editor.dart';
import '../../services/recurrence_service.dart';
import '../../widgets/category_selector.dart';
import '../../widgets/location_picker_sheet.dart';
import '../../widgets/recordatorio_dialog.dart';

class NoteBody extends StatelessWidget {
  const NoteBody({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final motion = CalendarSurfaces.motion(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
            child: motion == Duration.zero
                ? content
                : TweenAnimationBuilder<double>(
                    duration: motion,
                    tween: Tween(begin: 0, end: 1),
                    curve: Curves.easeOutCubic,
                    child: content,
                    builder: (_, v, child) => Transform.translate(
                      offset: Offset(0, 10 * (1 - v)),
                      child: Opacity(opacity: v, child: child),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class NoteEditorView extends StatefulWidget {
  const NoteEditorView({
    super.key,
    required this.draft,
    required this.fields,
    required this.save,
    this.onHelp,
    this.keys,
    this.onDiscard,
  });
  final NoteDraft draft;
  final NoteFields fields;
  final Future<void> Function() save;
  final TutorialController? keys;
  final VoidCallback? onHelp, onDiscard;
  @override
  State<NoteEditorView> createState() => _Editor();
}

class _Editor extends State<NoteEditorView> {
  bool saving = false, dirty = false;
  NoteDraft get draft => widget.draft;
  NoteFields get fields => widget.fields;
  void changed() {
    if (!dirty) setState(() => dirty = true);
  }

  Future<void> close() async {
    if (saving) return;
    if (dirty) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('¿Descartar los cambios?'),
          content: const Text('Los cambios que no hayas guardado se perderán.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Seguir editando'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Descartar'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
      widget.onDiscard?.call();
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/notas');
    }
  }

  Future<void> submit() async {
    if (saving) return;
    setState(() => saving = true);
    FocusScope.of(context).unfocus();
    try {
      await widget.save();
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> choose(bool start, bool date) async {
    final old = start ? draft.startTime : draft.endTime;
    DateTime value;
    if (date) {
      final picked = await showDatePicker(
        context: context,
        initialDate: old,
        firstDate: DateTime(old.year < 1900 ? old.year : 1900),
        lastDate: DateTime(old.year > 2200 ? old.year : 2200, 12, 31),
      );
      if (picked == null || !mounted) return;
      value = DateTime(
        picked.year,
        picked.month,
        picked.day,
        old.hour,
        old.minute,
      );
    } else {
      final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(old),
      );
      if (picked == null || !mounted) return;
      value = DateTime(
        old.year,
        old.month,
        old.day,
        picked.hour,
        picked.minute,
      );
    }
    if (start) {
      fields.setStartTime(value);
    } else {
      final first = draft.startTime;
      if (value.isBefore(first)) {
        value = date
            ? first
            : DateTime(
                first.year,
                first.month,
                first.day + 1,
                value.hour,
                value.minute,
              );
      }
      fields.setEndTime(value);
    }
    changed();
  }

  Future<void> reminder() async {
    final result = await showRecordatorioDialog(
      context: context,
      enabled: draft.alarmaCreada,
      initialTime: draft.alarmaCreada ? draft.alarmTime : draft.startTime,
      initialMode: draft.notificationMode,
      eventDate: draft.startTime,
    );
    if (!mounted || result == null) return;
    fields.setAlarmaCreada(result.enabled);
    fields.setNotificationMode(result.mode);
    if (result.enabled) fields.setAlarmaTime(result.time);
    fields.setAlarmaActivadaString(
      result.enabled
          ? 'A las ${TimeOfDay.fromDateTime(result.time).format(context)}'
          : 'Sin recordatorio',
    );
    changed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bg = CalendarSurfaces.background(dark);
    final accent = CalendarSurfaces.accent(dark);
    final ink = theme.colorScheme.onSurface;
    final line = CalendarSurfaces.divider(ink);
    final keys = widget.keys;
    Widget field(
      TextEditingController controller,
      String label, {
      int lines = 1,
      bool place = false,
    }) => TextField(
      controller: controller,
      minLines: lines > 2 ? 2 : 1,
      maxLines: lines,
      textCapitalization: TextCapitalization.sentences,
      onChanged: (_) {
        changed();
        if (place) fields.limpiarCoordenadas();
      },
      style: controller == fields.title
          ? CalendarSurfaces.title(ink, 17)
          : TextStyle(color: ink, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 13,
        ),
        suffixIcon: place
            ? IconButton(
                tooltip: 'Buscar ubicación',
                icon: Icon(Icons.location_searching, color: accent),
                onPressed: () async {
                  final location = await showLocationPicker(
                    context,
                    initialText: fields.site.text,
                    latitude: draft.latitude,
                    longitude: draft.longitude,
                  );
                  if (!mounted || location == null) return;
                  fields.applyUbicacion(location);
                  changed();
                },
              )
            : null,
      ),
    );
    Widget timeRow(bool start) {
      final date = start ? draft.startTime : draft.endTime;
      final label = start ? 'inicio' : 'fin';
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              start ? 'Inicio' : 'Fin',
              style: CalendarSurfaces.title(ink, 15),
            ),
            for (final isDate in [true, false])
              Tooltip(
                message: "${isDate ? 'Fecha' : 'Hora'} de $label",
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => choose(start, isDate),
                  child: Text(
                    isDate ? date.formatDateYMD : date.formatDateTime24H,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return EditorGuard(
      dirty: false,
      child: PopScope(
        canPop: !dirty && !saving,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && !saving) close();
        },
        child: Scaffold(
          backgroundColor: bg,
          appBar: AppBar(
            backgroundColor: bg,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: IconButton(
              tooltip: 'Cerrar',
              icon: const Icon(Icons.close),
              onPressed: saving ? null : close,
            ),
            title: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.onHelp == null ? 'Editar nota' : 'Añadir nota',
                style: CalendarSurfaces.title(ink),
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Guardar nota',
                onPressed: saving ? null : submit,
                icon: saving
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.check_circle_rounded, color: accent, size: 30),
              ),
            ],
          ),
          body: AbsorbPointer(
            absorbing: saving,
            child: NoteBody(
              children: [
                CalendarCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      KeyedSubtree(
                        key: keys?.keyButton13,
                        child: field(fields.title, 'Título'),
                      ),
                      line,
                      Column(
                        key: keys?.keyButton17,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          field(fields.notes, 'Observaciones', lines: 8),
                          line,
                          field(
                            fields.site,
                            'Ubicación',
                            place: true,
                            lines: 2,
                          ),
                          line,
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: CategoryChipsSelector(
                              selected: draft.categorias,
                              onChanged: (v) {
                                fields.setCategorias(v);
                                changed();
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                CalendarCard(
                  child: Column(
                    key: keys?.keyButton14,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [timeRow(true), line, timeRow(false)],
                  ),
                ),
                CalendarCard(
                  child: Column(
                    children: [
                      ListTile(
                        key: keys?.keyButton15,
                        leading: const CalendarMark(
                          Icons.notifications_outlined,
                        ),
                        title: const Text('Recordatorio'),
                        subtitle: Text(
                          kIsWeb
                              ? 'En la PWA, programa los avisos desde el Planificador.'
                              : draft.alarmaCreada
                              ? '${draft.alarmTime.formatDateYMD} · ${draft.alarmTime.formatDateTime24H}'
                              : 'Sin recordatorio',
                        ),
                        trailing: kIsWeb
                            ? null
                            : const Icon(Icons.chevron_right),
                        onTap: kIsWeb ? null : reminder,
                      ),
                      line,
                      ListTile(
                        leading: const CalendarMark(Icons.repeat),
                        title: const Text('Repetir'),
                        subtitle: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            isExpanded: true,
                            value: draft.recurrence,
                            items: [
                              if (!RecurrenceService.options.containsKey(
                                draft.recurrence,
                              ))
                                DropdownMenuItem(
                                  value: draft.recurrence,
                                  child: const Text(
                                    'Repetición personalizada',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              for (final entry
                                  in RecurrenceService.options.entries)
                                DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(
                                    entry.value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                fields.setRecurrence(v);
                                changed();
                              }
                            },
                          ),
                        ),
                      ),
                      line,
                      SwitchListTile(
                        key: keys?.keyButton16,
                        secondary: CalendarMark(
                          draft.isImportant
                              ? Icons.flag_rounded
                              : Icons.flag_outlined,
                          color: draft.isImportant ? Colors.deepOrange : null,
                        ),
                        title: const Text('Importante'),
                        value: draft.isImportant,
                        onChanged: (_) {
                          fields.toggleImportant();
                          changed();
                        },
                      ),
                    ],
                  ),
                ),
                if (widget.onHelp != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      key: keys?.keyNotasAyuda,
                      onPressed: widget.onHelp,
                      icon: const Icon(Icons.help_outline),
                      label: const Text('Ayuda'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
