import 'package:calendario2/app/components/calendar_cards.dart';
import 'package:calendario2/config/theme/calendar_surfaces.dart';

import '../../widgets/note_editor_view.dart';
import '../../../services/recurrence_service.dart';
import '../../../../../data/local/task_database.dart';
import '../../../services/notificaciones_service.dart';

import 'package:calendario2/app/components/toast.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/config/util/date_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:calendario2/app/modules/notas/widgets/location_picker_sheet.dart';

class NotasView extends ConsumerStatefulWidget {
  const NotasView({super.key, this.routeArguments});

  final Object? routeArguments;

  @override
  ConsumerState<NotasView> createState() => _NotasViewState();
}

class _NotasViewState extends ConsumerState<NotasView> {
  late Task _note;

  bool _deleting = false;
  bool _updating = false;

  @override
  void initState() {
    super.initState();

    final args = widget.routeArguments;
    final noteData = args is Map ? args['noteData'] : null;

    if (noteData is Task) {
      _note = noteData;
    } else {
      _note = Task();
    }
  }

  DateTime? get _start {
    final value = _note.startTimeMilliseconds;
    return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
  }

  DateTime? get _end {
    final value = _note.endTimeMilliseconds;
    return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
  }

  String _dateTime(DateTime? value) =>
      value == null ? '—' : value.formatDateTime24H.toString();

  String _date(DateTime? value) =>
      value == null ? '—' : value.formatDateYMMMd.toString();

  Future<void> _toggleImportant() async {
    final id = _note.id;
    if (id == null) {
      Toast.toast(context, msg: 'No se puede actualizar una nota sin ID.');
      return;
    }

    if (_updating || _deleting) return;
    setState(() => _updating = true);
    try {
      final current = await NotasDB.instance.select(id);
      if (!mounted) return;
      final updated = Task.fromMap(current.toMap())
        ..isImportant = !(_note.isImportant ?? false);
      await ref.read(notasListProvider.notifier).actualizarNota(updated);
      if (mounted) setState(() => _note = updated);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo confirmar el cambio. Revisa la nota antes de reintentar.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _openLocation() async {
    final location = _note.site?.trim();
    if (location == null || location.isEmpty) return;
    await showNavigationOptions(
      context,
      text: location,
      latitude: _note.latitude,
      longitude: _note.longitude,
    );
  }

  Future<void> _shareNote() async {
    final start = _start;
    final end = _end;

    await SharePlus.instance.share(
      ShareParams(
        text:
            'Titulo: ${_note.title ?? ''}'
            '\nNota: ${_note.notes ?? ''}'
            '\nInicio: ${_dateTime(start)} h. ${_date(start)}'
            '\nFin: ${_dateTime(end)} h. ${_date(end)}',
      ),
    );
  }

  void _editNote() {
    final id = _note.id;
    if (id == null) {
      Toast.toast(context, msg: 'No se puede editar una nota sin ID.');
      return;
    }

    context.push('/edit-notas', extra: {'id': id, 'noteData': _note});
  }

  Future<void> _deleteNote() async {
    final id = _note.id;
    if (id == null || _deleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Borrar nota'),
        content: const Text(
          'Se moverá a la papelera de esta cuenta en el dispositivo. Si está sincronizada, se eliminará también del calendario compartido.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'CANCELAR',
              style: TextStyle(color: Theme.of(dialogContext).primaryColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'BORRAR',
              style: TextStyle(
                color: Colors.red.shade300,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(notasListProvider.notifier).eliminarNota(_note);
      if (!mounted) return;
      Toast.toast(context, msg: 'Nota en la papelera');
      context.go('/notas');
    } catch (_) {
      if (mounted) {
        Toast.toast(
          context,
          msg: 'No se pudo mover la nota. Actualiza la lista e inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    final bg = CalendarSurfaces.background(dark);
    final accent = CalendarSurfaces.accent(dark);
    final line = CalendarSurfaces.divider(ink);
    final important = _note.isImportant == true;
    final place = _note.site?.trim() ?? '';
    final title = _note.title?.trim() ?? '';
    final notes = _note.notes?.trim() ?? '';
    Widget row(IconData icon, String name, String value) => ListTile(
      leading: CalendarMark(icon),
      title: Text(name),
      subtitle: Text(value),
    );
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: BackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/notas');
            }
          },
        ),
        title: Text('Nota', style: CalendarSurfaces.title(ink)),
        actions: [
          IconButton(
            tooltip: 'Editar nota',
            icon: Icon(Icons.edit_outlined, color: accent),
            onPressed: _deleting || _updating ? null : _editNote,
          ),
          PopupMenuButton<String>(
            enabled: !_deleting && !_updating,
            tooltip: 'Más opciones',
            icon: const Icon(Icons.more_horiz_rounded),
            position: PopupMenuPosition.under,
            color: CalendarSurfaces.panel(dark),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            itemBuilder: (_) => [
              for (final share in [true, false])
                PopupMenuItem(
                  value: share ? 'share' : 'delete',
                  child: Row(
                    children: [
                      Icon(
                        share ? Icons.share_outlined : Icons.delete_outline,
                        color: share ? accent : theme.colorScheme.error,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(share ? 'Compartir nota' : 'Eliminar nota'),
                      ),
                    ],
                  ),
                ),
            ],
            onSelected: (value) {
              if (value == 'share') {
                _shareNote();
              } else {
                _deleteNote();
              }
            },
          ),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _deleting,
        child: NoteBody(
          children: [
            if (_deleting) const LinearProgressIndicator(),
            CalendarCard(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      title.isEmpty ? 'Sin título' : title,
                      style: CalendarSurfaces.title(ink, 22),
                    ),
                    if (notes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      SelectableText(
                        notes,
                        style: TextStyle(
                          height: 1.42,
                          fontSize: 16,
                          color: ink,
                        ),
                      ),
                    ],
                    if (_note.categorias.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final name in _note.categorias)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: .12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                child: Text(
                                  name,
                                  style: TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            CalendarCard(
              child: Column(
                children: [
                  row(
                    Icons.calendar_today_outlined,
                    'Inicio',
                    '${_dateTime(_start)} · ${_date(_start)}',
                  ),
                  line,
                  row(
                    Icons.event_available_outlined,
                    'Fin',
                    '${_dateTime(_end)} · ${_date(_end)}',
                  ),
                  if (_note.recurrence.isNotEmpty) ...[
                    line,
                    row(
                      Icons.repeat,
                      'Repetir',
                      RecurrenceService.labelFor(_note.recurrence),
                    ),
                  ],
                  if (_note.isAlarmaCreated == true) ...[
                    line,
                    ValueListenableBuilder<Map<int, String>>(
                      valueListenable: NotificacionesService.instance.estados,
                      builder: (_, states, _) => row(
                        Icons.notifications_outlined,
                        'Recordatorio',
                        [
                          _note.alarmaActivadaString ?? 'Activado',
                          ?states[_note.idAlarma ?? _note.id],
                        ].join(' · '),
                      ),
                    ),
                  ],
                  if (place.isNotEmpty) ...[
                    line,
                    ListTile(
                      leading: const CalendarMark(Icons.location_on_outlined),
                      title: Text(place),
                      subtitle: const Text('Abrir en mapas'),
                      trailing: const Icon(Icons.open_in_new, size: 19),
                      onTap: _openLocation,
                    ),
                  ],
                ],
              ),
            ),
            CalendarCard(
              child: Column(
                children: [
                  ListTile(
                    leading: CalendarMark(
                      _note.isCompleted
                          ? Icons.check_circle_outline
                          : Icons.schedule,
                    ),
                    title: Text(_note.isCompleted ? 'Completada' : 'Pendiente'),
                  ),
                  line,
                  SwitchListTile(
                    secondary: CalendarMark(
                      important ? Icons.flag_rounded : Icons.flag_outlined,
                      color: important ? Colors.deepOrange : null,
                    ),
                    title: const Text('Importante'),
                    value: important,
                    onChanged: _updating ? null : (_) => _toggleImportant(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
