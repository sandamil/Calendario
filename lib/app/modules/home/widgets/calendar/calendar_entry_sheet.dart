import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:calendario2/app/components/editor_guard.dart';
import 'package:calendario2/app/components/calendar_page.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../components/ad_banner_slot.dart';
import '../../../../data/local/calendar_database.dart';
import '../../../../data/model/cuadrante_day.dart';
import '../../../../data/model/turno_type.dart';
import '../../../notas/providers/add_nota_provider.dart';
import '../../../sync/services/spaces.dart';
import '../../../sync/views/spaces_view.dart' show reason;
import '../../providers/calendar_providers.dart';
import '../../utils/shift_conflict_dialog.dart';
import 'calendar_add_note_sheet.dart';
import 'dialog_add_turnos_to_calendar.dart';

typedef CalendarWriter = Future<void> Function(
  String operation, {
  required RowData params,
});
final calendarWriterProvider = Provider<CalendarWriter>(
  (ref) => (operation, {required params}) async {
    final uid = ref.read(activeSpacesProvider)?.uid;
    if (uid == null) throw StateError('Sesión cambiada');
    await writeShared(operation, params, uid: uid);
  },
);

Future<void> openCalendarEntry(
  BuildContext context,
  DateTime date, {
  required bool note,
  bool closeDay = false,
}) async {
  final parent = Navigator.of(context);
  if (closeDay) parent.pop();
  await showModalBottomSheet<void>(
    context: closeDay ? parent.overlay!.context : context,
    isScrollControlled: true,
    enableDrag: false,
    showDragHandle: false,
    constraints: const BoxConstraints(maxWidth: 680),
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => CalendarPage(
      child: CalendarEntrySheet(day: date, note: note),
    ),
  );
}

class CalendarEntrySheet extends ConsumerStatefulWidget {
  const CalendarEntrySheet({super.key, required this.day, required this.note});
  final DateTime day;
  final bool note;
  @override
  ConsumerState<CalendarEntrySheet> createState() => _EntryState();
}

class _EntryState extends ConsumerState<CalendarEntrySheet> {
  AddNotaState? initialNote;
  String? destination, owner, error;
  final keyForSave = eventKey();
  TurnoType? shift;
  bool busy = false;

  Future<void> save() async {
    if (busy || (!widget.note && shift == null)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final online = destination != null;
    var queued = false;
    final spaces = ref.read(activeSpacesProvider);
    final target = spaces?.writable
        .where((v) => v['id'] == destination)
        .firstOrNull;
    if (online && (target == null || owner != spaces?.uid)) {
      setState(
        () => error = 'Comprueba la conexión y el permiso para añadir en este calendario.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final date = widget.note ? ref.read(addNotaProvider).startTime : widget.day;
    final day = DateTime(date.year, date.month, date.day);
    try {
      if (widget.note) {
        final data = ref.read(addNotaProvider);
        final form = ref.read(addNotaProvider.notifier);
        if (online) {
          if (form.title.text.trim().isEmpty) {
            setState(() => error = 'Escribe un título para la nota.');
            return;
          }
          await ref.read(calendarWriterProvider)(
            'save_shared_calendar_note',
            params: {
              'p_calendar_id': destination,
              'p_sync_key': keyForSave,
              'p_expected_revision': 0,
              'p_title': form.title.text.trim(),
              'p_content': form.notes.text,
              'p_site': form.site.text,
              'p_note_date': civil(data.startTime),
              'p_start_time_ms': data.startTime.millisecondsSinceEpoch,
              'p_end_time_ms': data.endTime.millisecondsSinceEpoch,
              'p_is_important': data.isImportant,
              'p_notification_mode': 'notificacion',
            },
          );
        } else if (!await form.saveNota()) {
          if (mounted) {
            setState(() => error = 'No se ha podido guardar la nota.');
          }
          return;
        }
      } else {
        final t = shift!;
        final candidate = CuadranteDay(
          cuadranteName: online ? target!['name'] : 'Turnos sueltos',
          dateTime: day,
          color: t.color,
          description: t.description,
          startHour: t.startHour,
          endHour: t.endHour,
          title: t.title,
        );
        final existing = online
            ? [
                for (final event in ref.read(cloudEventsProvider))
                  if (!event.note && event.calendar['id'] == destination)
                    CuadranteDay(
                      dateTime: DateTime.tryParse(event.day),
                      title: event.title,
                      startHour: event.row['start_hour'],
                      endHour: event.row['end_hour'],
                      description: event.row['description'],
                    ),
              ]
            : await CalendarioDB.db.shiftsAround(day);
        if (!mounted) return;
        final allowed = await confirmShiftConflicts(
          context,
          candidate: candidate,
          existing: existing,
        );
        if (!allowed || !mounted) return;
        if (online) {
          final current = ref.read(activeSpacesProvider);
          if (current?.uid != owner ||
              !(current?.writable.any((c) => c['id'] == destination) ??
                  false)) {
            setState(() => error = 'Comprueba los permisos del calendario.');
            return;
          }

          await ref.read(calendarWriterProvider)(
            'save_shared_calendar_shift',
            params: {
              'p_calendar_id': destination,
              'p_sync_key': keyForSave,
              'p_expected_revision': 0,
              'p_title': t.title,
              'p_description': t.description ?? '',
              'p_shift_date': civil(day),
              'p_start_hour': t.startHour ?? '',
              'p_end_hour': t.endHour ?? '',
              'p_color': t.color ?? target!['color'],
            },
          );
        } else {
          final id = await CalendarioDB.db.addCuadranteItem(candidate);
          if (id <= 0) throw StateError('Turno sin guardar');
        }
      }
    } on QueuedChange {
      queued = true;
    } catch (e) {
      if (mounted) {
        setState(
          () => error = online ? reason(e) : 'No se pudo confirmar el cambio. Revisa la agenda antes de repetir.',
        );
      }
      return;
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (!mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.maybeOf(context);
    container.read(focusedMonthProvider.notifier).setFocusedDay(day);
    container.read(selectedDayProvider.notifier).setSelectedDay(day);
    container
        .read(selectedDayTurnosProvider.notifier)
        .setTurnos(indexedShifts(day, container.read(cuadranteMapProvider)));
    if (online) {
      container.invalidate(cloudMonthProvider);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android && !queued) {
      HapticFeedback.selectionClick();
    }
    Navigator.of(context).pop();
    if (!online) {
      messenger?.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: CalendarEntrance(
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  color: Colors.greenAccent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(widget.note ? 'Nota guardada' : 'Turno guardado'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (online) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            queued
                ? 'Pendiente de enviar · Mis calendarios'
                : "Guardado en ${target!['name']}${spaces!.hidden.contains(destination) ? ' · Calendario oculto' : ''}",
          ),
        ),
      );
      return;
    }
    if (widget.note) return;
    try {
      await container.read(cuadranteMapProvider.notifier).reload();

      container
          .read(selectedDayTurnosProvider.notifier)
          .setTurnos(indexedShifts(day, container.read(cuadranteMapProvider)));
    } catch (_) {
      if (messenger != null && messenger.mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Guardado. Vuelve a abrir la agenda para actualizarla.',
            ),
          ),
        );
      }
    }
  }

  Widget _destinationField(
    BuildContext context,
    Spaces? spaces,
    AsyncValue<Spaces?> state,
  ) {
    final list = spaces?.writable.toList() ?? <RowData>[];
    final target = owner == spaces?.uid
        ? list.where((v) => v['id'] == destination).firstOrNull
        : null;
    final online = destination != null;
    final missing = online && target == null;
    final colors = Theme.of(context).colorScheme;
    final date = MaterialLocalizations.of(context).formatMediumDate(widget.day);
    final counts = <String, int>{};
    for (final c in list) {
      counts.update(c['name'], (n) => n + 1, ifAbsent: () => 1);
    }
    final hidden = online && (spaces?.hidden.contains(destination) ?? false);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.isNotEmpty || online)
            DropdownButtonFormField<String>(
              key: ValueKey((owner, destination, missing)),
              initialValue: destination ?? '',
              isExpanded: true,
              itemHeight: null,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.calendar_month_outlined),
                labelText: 'Guardar en',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(
                  value: '',
                  child: Text('Agenda del dispositivo'),
                ),
                if (missing)
                  DropdownMenuItem(
                    value: destination,
                    enabled: false,
                    child: const Text('Calendario no disponible'),
                  ),
                for (final c in list.where(
                  (v) => !missing || v['id'] != destination,
                ))
                  DropdownMenuItem(
                    value: c['id'] as String,
                    child: Row(
                      children: [
                        Icon(Icons.circle, size: 14, color: tint(c)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            counts[c['name']]! > 1
                                ? "${c['name']} · ${c['id'].toString().split('-').first}"
                                : c['name'],
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              onChanged: (id) => setState(() {
                destination = id == '' ? null : id;
                owner = destination == null ? null : spaces?.uid;
                error = null;
              }),
            )
          else
            const Text('Guardar en · Agenda del dispositivo'),
          const SizedBox(height: 6),
          if (missing || state.hasError)
            TextButton(
              onPressed: () => ref.invalidate(spacesProvider),
              child: const Text('Calendarios no disponibles · Reintentar'),
            )
          else if (state.isLoading && spaces == null)
            const LinearProgressIndicator(),
          Text(
            online
                ? missing
                      ? 'Elige otro destino o recupera el acceso.'
                      : "Visible para quienes tienen acceso a ${target!['name']}. ${widget.note ? 'Se comparte la ubicación escrita. Se guarda una sola fecha, sin categorías ni avisos.' : '$date · Sin avisos personales.'}${hidden ? ' Está oculto en tu agenda.' : ''}"
                : widget.note
                ? 'Nota local con categorías y avisos en Android.'
                : '$date · Se agrupa en «Turnos sueltos».',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spaces = ref.watch(activeSpacesProvider);
    final state = ref.watch(spacesProvider);
    final missing =
        destination != null &&
        (owner != spaces?.uid ||
            !(spaces?.writable.any((c) => c['id'] == destination) ?? false));
    final online = destination != null;
    final colors = Theme.of(context).colorScheme;

    final ready = !busy && !missing && (widget.note || shift != null);

    final form = widget.note ? ref.watch(addNotaProvider.notifier) : null;
    final fields = [
      if (form != null) ...[form.title, form.notes, form.site],
    ];
    final note = widget.note ? ref.watch(addNotaProvider) : null;
    final before = initialNote;
    final edited =
        note != null &&
        before != null &&
        (note.startTime != before.startTime ||
            note.endTime != before.endTime ||
            note.isImportant != before.isImportant ||
            note.alarmaCreada != before.alarmaCreada ||
            note.alarmTime != before.alarmTime ||
            note.notificationMode != before.notificationMode ||
            note.recurrence != before.recurrence ||
            note.categorias.isNotEmpty ||
            note.latitude != before.latitude ||
            note.longitude != before.longitude);
    return ListenableBuilder(
      listenable: Listenable.merge(fields),
      builder: (_, child) => EditorGuard(
        busy: busy,
        dirty: shift != null || edited || fields.any((c) => c.text.isNotEmpty),
        onClosed: () {
          if (mounted && widget.note) {
            ref.read(addNotaProvider.notifier).resetForm();
          }
        },
        child: child!,
      ),
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: AnimatedPadding(
            duration: CalendarSurfaces.motion(context),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 12, 4),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Cerrar',
                        onPressed: busy
                            ? null
                            : () => Navigator.maybePop(context),
                        icon: const Icon(Icons.close),
                      ),
                      Expanded(
                        child: Text(
                          widget.note ? 'Nueva nota' : 'Nuevo turno',
                          textAlign: TextAlign.center,
                          style: CalendarSurfaces.title(colors.onSurface, 18),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      FilledButton(
                        onPressed: ready ? save : null,
                        child: busy
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Añadir'),
                      ),
                    ],
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error!,
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                  ),
                Flexible(
                  child: AbsorbPointer(
                    absorbing: busy,
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _destinationField(context, spaces, state),
                          if (widget.note)
                            CalendarAddNoteSheet(
                              onReady: () {
                                initialNote = ref.read(addNotaProvider);
                              },
                              selectedDate: widget.day,
                              online: online,
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                              ),
                              child: AddTurnostoCalendar(
                                selected: shift,
                                onSelected: (t) => setState(() {
                                  shift = t;
                                  error = null;
                                }),
                              ),
                            ),
                          const AdBannerSlot(),
                        ],
                      ),
                    ),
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
