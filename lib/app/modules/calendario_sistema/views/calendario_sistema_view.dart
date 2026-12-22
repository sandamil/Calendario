import 'package:calendario2/app/data/local/taskDatabase.dart';
import 'package:calendario2/app/data/model/taskModel.dart';
import 'package:calendario2/app/modules/calendario_sistema/services/system_calendar_service.dart';
import 'package:calendario2/app/modules/notas/services/recurrence_service.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Calendario del sistema: importar sus eventos (Google, otras apps)
/// como notas y exportar las notas próximas al calendario del teléfono.
/// Así "vincular Google" funciona sin OAuth directo con Google.
class CalendarioSistemaView extends StatefulWidget {
  const CalendarioSistemaView({super.key});

  @override
  State<CalendarioSistemaView> createState() => _CalendarioSistemaViewState();
}

class _CalendarioSistemaViewState extends State<CalendarioSistemaView> {
  static const _windowDays = 90;

  bool? _hasPermission;
  bool _busy = false;
  String? _message;

  bool get _supported => SystemCalendarService.isSupportedPlatform;

  @override
  void initState() {
    super.initState();
    if (_supported) _refreshPermission();
  }

  Future<void> _refreshPermission() async {
    try {
      final granted = await SystemCalendarService.hasPermission();
      if (mounted) setState(() => _hasPermission = granted);
    } catch (_) {
      if (mounted) setState(() => _hasPermission = false);
    }
  }

  Future<void> _requestPermission() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final granted = await SystemCalendarService.requestPermission();
      setState(() {
        _hasPermission = granted;
        _message = granted
            ? 'Permiso concedido. Ya puedes importar y exportar.'
            : 'Sin permiso de calendario: no se puede continuar.';
      });
    } catch (error) {
      setState(() => _message = 'No se pudo pedir el permiso: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  (int, int) _window() {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day);
    final to = from.add(const Duration(days: _windowDays));
    return (from.millisecondsSinceEpoch, to.millisecondsSinceEpoch);
  }

  Future<void> _importFromSystem() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final (fromMs, toMs) = _window();
      final events = await SystemCalendarService.listEvents(fromMs, toMs);
      final existing = await NotasDB.instance.getNotesFromDB();
      final seen = <String>{
        for (final note in existing)
          if (note.startTimeMilliseconds != null)
            SystemCalendarService.importKey(
              note.title ?? '',
              note.startTimeMilliseconds!,
            ),
      };
      var imported = 0;
      var skipped = 0;
      for (final event in events) {
        final key = SystemCalendarService.importKey(event.title, event.startMs);
        if (!seen.add(key)) {
          skipped++;
          continue;
        }
        await NotasDB.instance.insertNotas(
          Task(
            title: event.title,
            notes: event.description,
            site: 'Calendario del sistema',
            startTimeMilliseconds: event.startMs,
            endTimeMilliseconds: event.endMs > event.startMs
                ? event.endMs
                : event.startMs + 3600000,
          ),
        );
        imported++;
      }
      setState(
        () => _message =
            'Importados $imported eventos (${events.length} en el sistema, '
            '$skipped ya existían como notas).',
      );
    } catch (error) {
      setState(() => _message = 'Error al importar: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportToSystem() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final now = DateTime.now();
      final from = DateTime(now.year, now.month, now.day);
      final to = from.add(const Duration(days: _windowDays));
      final events = await SystemCalendarService.listEvents(
        from.millisecondsSinceEpoch,
        to.millisecondsSinceEpoch,
      );
      final seen = <String>{
        for (final event in events)
          SystemCalendarService.exportKey(event.title, event.startMs),
      };
      final notes = await NotasDB.instance.getNotesFromDB();
      final occurrences = RecurrenceService.expandAll(
        notes.where((note) => !note.isCompleted),
        from,
        to,
      );
      var created = 0;
      var skipped = 0;
      for (final occurrence in occurrences) {
        final startMs = occurrence.startTimeMilliseconds;
        if (startMs == null) continue;
        final title = (occurrence.title ?? '').trim();
        if (title.isEmpty) continue;
        final key = SystemCalendarService.exportKey(title, startMs);
        if (!seen.add(key)) {
          skipped++;
          continue;
        }
        final id = await SystemCalendarService.createEvent(
          title: title,
          description: occurrence.notes,
          startMs: startMs,
          endMs: occurrence.endTimeMilliseconds ?? startMs + 3600000,
        );
        if (id != null) created++;
      }
      setState(
        () => _message =
            'Exportadas $created notas al calendario del sistema '
            '($skipped ya estaban allí).',
      );
    } catch (error) {
      setState(() => _message = 'Error al exportar: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final granted = _hasPermission ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendario del sistema'),
        foregroundColor: PRIMARY_COLOR,
      ),
      body: ListView(
        padding: EdgeInsets.all(16.w),
        children: [
          const Text(
            'Tu cuenta de Google y las demás apps ya publican sus eventos en '
            'el calendario del teléfono. Desde aquí puedes importar esos '
            'eventos como notas de la app, y exportar tus notas próximas '
            'a ese calendario, sin iniciar sesión con Google dentro de la app.',
          ),
          SizedBox(height: 16.h),
          if (!_supported)
            const Text(
              'Disponible en Android. En otros sistemas todavía no está '
              'integrado el calendario del sistema.',
            )
          else ...[
            Text(granted ? 'Permiso concedido' : 'Sin permiso de calendario'),
            SizedBox(height: 8.h),
            FilledButton.icon(
              onPressed: _busy ? null : _requestPermission,
              icon: const Icon(Icons.calendar_month_outlined),
              label: const Text('Dar permiso de calendario'),
            ),
            SizedBox(height: 12.h),
            FilledButton.icon(
              onPressed: (_busy || !granted) ? null : _importFromSystem,
              icon: const Icon(Icons.download_outlined),
              label: const Text(
                'Importar eventos del sistema como notas (90 días)',
              ),
            ),
            SizedBox(height: 12.h),
            FilledButton.icon(
              onPressed: (_busy || !granted) ? null : _exportToSystem,
              icon: const Icon(Icons.upload_outlined),
              label: const Text('Exportar mis notas próximas (90 días)'),
            ),
          ],
          if (_busy) ...[
            SizedBox(height: 16.h),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_message != null) ...[SizedBox(height: 16.h), Text(_message!)],
          SizedBox(height: 16.h),
          const Text(
            'La importación evita duplicados por título y día; la '
            'exportación, por título e instante exacto. Las notas ya '
            'completadas no se exportan.',
          ),
        ],
      ),
    );
  }
}
