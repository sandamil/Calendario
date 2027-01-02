import 'package:calendario2/app/components/calendar_page.dart';

import 'dart:async';

import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/modules/calendario_sistema/services/system_calendar_service.dart';
import 'package:calendario2/app/modules/notas/services/recurrence_service.dart';
import 'package:calendario2/app/modules/ayuda/wiki/wiki_screen.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:material_ui/material_ui.dart';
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
  bool _autoImport = false;
  String? _message;

  bool get _supported => SystemCalendarService.isSupportedPlatform;

  @override
  void initState() {
    super.initState();
    if (_supported) {
      _refreshPermission();
      unawaited(_loadAutoImport());
    }
  }

  Future<void> _loadAutoImport() async {
    final enabled = await SystemCalendarService.isAutoImportEnabled();
    if (mounted) setState(() => _autoImport = enabled);
  }

  Future<void> _refreshPermission() async {
    try {
      final granted = await SystemCalendarService.hasPermission();
      if (mounted) setState(() => _hasPermission = granted);
      if (granted) unawaited(_runAutoImportIfEnabled());
    } catch (_) {
      if (mounted) setState(() => _hasPermission = false);
    }
  }

  Future<void> _runAutoImportIfEnabled() async {
    final imported = await SystemCalendarService.tryAutoImport();
    if (mounted && imported > 0) {
      setState(
        () => _message =
            'Importación automática: $imported eventos nuevos como notas.',
      );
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
            ? 'Lectura autorizada. Al exportar se solicitará permiso de escritura.'
            : 'Sin permiso de calendario: no se puede continuar.';
      });
    } catch (error) {
      setState(() => _message = 'No se pudo pedir el permiso: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<({int days, Set<int> calendarIds})?> _showImportDialog() async {
    List<SystemCalendarInfo> calendars = const [];
    try {
      calendars = await SystemCalendarService.listCalendars();
    } catch (_) {
      calendars = const [];
    }
    if (!mounted) return null;
    var days = 90;
    final selected = <int>{
      for (final calendar in calendars)
        if (!SystemCalendarService.isHolidayCalendarName(calendar.name))
          calendar.id,
    };
    return showDialog<({int days, Set<int> calendarIds})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Importar eventos'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Desmarca los calendarios que NO quieras importar como '
                  'notas. Ojo con los calendarios de días festivos: si no '
                  'los quieres como notas, déjalos desmarcados (o '
                  'desactívalos antes en tu app de calendario). Los de '
                  'festivos vienen desmarcados por defecto.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Periodo',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                RadioGroup<int>(
                  groupValue: days,
                  onChanged: (value) {
                    if (value != null) setDialogState(() => days = value);
                  },
                  child: Column(
                    children: [
                      for (final period in SystemCalendarService.importPeriods)
                        RadioListTile<int>(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(period.label),
                          value: period.days,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Calendarios',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                if (calendars.isEmpty)
                  const Text(
                    'No se pudieron listar los calendarios: se importarán '
                    'todos los del sistema.',
                  )
                else
                  for (final calendar in calendars)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      secondary: Container(
                        width: 14.w,
                        height: 14.w,
                        decoration: BoxDecoration(
                          color: Color(calendar.color ?? 0xFF607D8B),
                          shape: BoxShape.circle,
                        ),
                      ),
                      title: Text(calendar.name),
                      value: selected.contains(calendar.id),
                      onChanged: (checked) {
                        setDialogState(() {
                          if (checked == true) {
                            selected.add(calendar.id);
                          } else {
                            selected.remove(calendar.id);
                          }
                        });
                      },
                    ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: calendars.isNotEmpty && selected.isEmpty
                  ? null
                  : () => Navigator.of(dialogContext).pop((
                      days: days,
                      calendarIds: calendars.isEmpty
                          ? <int>{}
                          : Set<int>.from(selected),
                    )),
              child: const Text('Importar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _importFromSystem() async {
    final config = await _showImportDialog();
    if (config == null || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final now = DateTime.now();
      final from = DateTime(now.year, now.month, now.day);
      final to = from.add(Duration(days: config.days));
      final result = await SystemCalendarService.importEvents(
        fromMs: from.millisecondsSinceEpoch,
        toMs: to.millisecondsSinceEpoch,
        calendarIds: config.calendarIds.isEmpty ? null : config.calendarIds,
      );
      setState(
        () => _message =
            'Importados ${result.imported} eventos nuevos, '
            '${result.updated} actualizados (${result.total} en el '
            'periodo, ${result.skipped} sin cambios).',
      );
    } catch (error) {
      setState(() => _message = 'Error al importar: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showHelp() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cómo traer otros calendarios aquí'),
        content: const SingleChildScrollView(
          child: Text(
            'Todo lo que se importa aquí viene del calendario del sistema '
            'de Android (la app «Calendario» del teléfono). Para que un '
            'calendario aparezca ahí, primero hay que llevarlo al sistema:\n\n'
            '1) Google Calendar\n'
            '• En el teléfono: Ajustes del sistema → Contraseñas y cuentas '
            '→ Añadir cuenta → Google. Activa la sincronización de '
            '«Calendario» con tu cuenta.\n'
            '• Si no entran los eventos: abre Google Calendar y en '
            'Ajustes activa «Sincronizar» de esa cuenta/calendario.\n\n'
            '2) Outlook, iCloud u otros servicios\n'
            '• Añade la cuenta igual que la de Google (Ajustes → cuentas) '
            'si el servicio lo permite.\n'
            '• Si no: exporta el calendario a un archivo .ics desde la '
            'web del servicio (en Google Calendar web: Ajustes → '
            'Importar y exportar → Exportar). Descarga el .ics en el '
            'teléfono y ábrelo con la app Calendario del sistema: se '
            'importa a un calendario local y ya podrás traerlo aquí.\n\n'
            '3) Calendarios que NO quieres importar\n'
            'Los de días festivos («Fiestas en España», etc.) se ofrecen '
            'desmarcados en el diálogo de importar. Si no quieres que '
            'entren nunca, desmarca esos calendarios al importar o '
            'desactívalos en tu app de calendario del sistema.\n\n'
            'Con la importación automática activada, los eventos nuevos '
            'que aparezcan en el calendario del sistema se convertirán '
            'en notas cada vez que abras la app.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              openWikiEntry(context, 'calendario-sistema');
            },
            child: const Text('Ver en la Wiki'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _onAutoImportChanged(bool value) async {
    setState(() {
      _autoImport = value;
      _busy = true;
      _message = null;
    });
    await SystemCalendarService.setAutoImportEnabled(value);
    if (value) {
      final imported = await SystemCalendarService.tryAutoImport();
      if (mounted) {
        setState(
          () => _message = imported > 0
              ? 'Importación automática activada: $imported eventos nuevos '
                    'como notas.'
              : 'Importación automática activada: sin eventos nuevos.',
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _exportToSystem() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final calendars = (await SystemCalendarService.listCalendars())
          .where((c) => c.writable)
          .toList();
      if (!mounted) return;
      if (calendars.isEmpty) {
        throw StateError('No hay calendarios con permiso de escritura.');
      }
      final destino = await showDialog<int>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Exportar notas a…'),
          children: [
            for (final c in calendars)
              ListTile(
                title: Text(c.name),
                subtitle: Text(c.account ?? c.accountType ?? ''),
                onTap: () => Navigator.pop(ctx, c.id),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      );
      if (destino == null) return;
      if (!await SystemCalendarService.requestWrite()) {
        throw StateError('Se necesita permiso de escritura para exportar.');
      }
      final now = DateTime.now();
      final from = DateTime(now.year, now.month, now.day);
      final to = from.add(const Duration(days: _windowDays));
      final events = await SystemCalendarService.listEvents(
        from.millisecondsSinceEpoch,
        to.millisecondsSinceEpoch,
      );
      final existingByKey = <String, SystemCalendarEvent>{
        for (final event in events)
          if (event.calendarId == destino)
            SystemCalendarService.exportKey(event.title, event.startMs): event,
      };
      final seen = <String>{};
      final notes = await NotasDB.instance.getNotesFromDB();
      final occurrences = RecurrenceService.expandAll(
        notes.where((note) => !note.isCompleted),
        from,
        to,
      );
      var created = 0;
      var updated = 0;
      for (final occurrence in occurrences) {
        final startMs = occurrence.startTimeMilliseconds;
        if (startMs == null) continue;
        final title = (occurrence.title ?? '').trim();
        if (title.isEmpty) continue;
        final endMs = occurrence.endTimeMilliseconds ?? startMs + 3600000;
        final key = SystemCalendarService.exportKey(title, startMs);
        final existente = existingByKey[key];
        if (!seen.add(key)) continue;
        if (existente != null) {
          // Ya hay un evento equivalente: se edita en el sistema en vez
          // de duplicarlo (si la plataforma lo permite).

          final ok = await SystemCalendarService.updateEvent(
            id: existente.id,
            title: title,
            description: occurrence.notes,
            location: occurrence.site,
            startMs: startMs,
            endMs: endMs,
          );
          if (ok) updated++;
          continue;
        }

        final id = await SystemCalendarService.createEvent(
          calendarId: destino,
          title: title,
          description: occurrence.notes,
          location: occurrence.site,
          startMs: startMs,
          endMs: endMs,
        );
        if (id != null) created++;
      }
      setState(
        () => _message =
            'Exportadas $created notas al calendario del sistema '
            'y actualizadas $updated ya existentes.',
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
    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Calendario del sistema'),
          ),
          foregroundColor: primaryColor,
          actions: [
            IconButton(
              tooltip: 'Cómo importar otros calendarios',
              icon: const Icon(Icons.help_outline_rounded),
              onPressed: _showHelp,
            ),
          ],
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
              CalendarCard(
                child: ListTile(
                  leading: CalendarMark(
                    granted ? Icons.verified_user_outlined : Icons.lock_outline,
                  ),
                  title: Text(
                    granted ? 'Permiso concedido' : 'Sin permiso de calendario',
                  ),
                ),
              ),
              SizedBox(height: 8.h),
              if (!granted)
                FilledButton.icon(
                  onPressed: _busy ? null : _requestPermission,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: const Text('Dar permiso de calendario'),
                ),
              SizedBox(height: 12.h),
              FilledButton.icon(
                onPressed: (_busy || !granted) ? null : _importFromSystem,
                icon: const Icon(Icons.download_outlined),
                label: const Text('Importar eventos del sistema como notas'),
              ),
              SizedBox(height: 12.h),
              CalendarCard(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Importar automáticamente'),
                  subtitle: const Text(
                    'Convierte en notas los eventos nuevos del calendario del '
                    'sistema cada vez que abres la app.',
                  ),
                  value: _autoImport,
                  onChanged: (_busy || !granted) ? null : _onAutoImportChanged,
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
            if (_message != null) ...[
              SizedBox(height: 16.h),
              Semantics(liveRegion: true, child: Text(_message!)),
            ],
            SizedBox(height: 16.h),
            const Text(
              'La importación evita duplicados por título y día; la '
              'exportación, por título e instante exacto. Las notas ya '
              'completadas no se exportan.',
            ),
          ],
        ),
      ),
    );
  }
}
