import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../data/local/calendar_database.dart';
import '../../../data/local/task_database.dart';
import '../../sync/services/sync_events.dart';
import '../../ajustes/views/pages/util/notifications/notifications.dart';
import 'notificaciones_service.dart';

class AndroidCalendar {
  static const channel = MethodChannel('calendario/widgets');
  static final instance = AndroidCalendar();
  AppLifecycleListener? _listener;
  Timer? _timer;
  Timer? _recovery;
  void scheduleRecovery() {
    if (!enabled) return;
    _recovery?.cancel();
    _recovery = Timer(
      const Duration(milliseconds: 600),
      () => unawaited(recover()),
    );
  }

  bool _running = false;
  bool _again = false;
  bool get enabled =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<void> start(void Function(String) open) async {
    if (!enabled) return;
    Notifications.instance.abrir = open;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'open') open(call.arguments as String);
    });
    if (_listener == null) {
      _listener = AppLifecycleListener(
        onResume: () {
          refresh();
          scheduleRecovery();
        },
      );
      SyncEvents.instance.localChanges.listen((_) => refresh());
      SyncEvents.instance.changes.listen((_) {
        refresh();
        scheduleRecovery();
      });
      scheduleRecovery();
    }
    final initial = Notifications.instance.inicial;
    Notifications.instance.inicial = null;
    if (initial != null) open(initial);
    try {
      final target = await channel.invokeMethod<String>('target');
      if (target != null) open(target);
    } on MissingPluginException {
      return;
    }
  }

  void refresh() {
    if (!enabled) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 350), () async {
      try {
        await channel.invokeMethod<void>('refresh');
      } catch (e) {
        debugPrint('Widgets: $e');
      }
    });
  }

  Future<void> recover() async {
    if (!enabled) return;
    _recovery?.cancel();
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      final service = NotificacionesService.instance;
      await service.actualizarZona();
      final notes = await NotasDB.instance.getNotesFromDB();
      final previous = await service.pendientes();
      final valid = <String>{};
      for (final note in notes) {
        final id = note.idAlarma ?? note.id;
        final ms = note.alarmaTimestamp;
        if (id == null ||
            ms == null ||
            note.isCompleted ||
            note.isAlarmaCreated != true) {
          continue;
        }
        valid.add('nota:$id');
        await service.programarNota(
          id: id,
          titulo: 'Nota: ${note.title ?? ""}',
          mensaje: note.notes ?? '',
          fechaRecordatorio: DateTime.fromMillisecondsSinceEpoch(ms),
          modoAviso: note.notificationMode,
          recurrence: note.recurrence,
        );
      }
      for (final req in previous) {
        if ((req.payload?.startsWith('nota:') == true &&
            !valid.contains(req.payload))) {
          await service.cancelar(req.id);
        }
      }
      await CalendarioDB.db.recuperarTurnos();
    } catch (e) {
      debugPrint('Recuperación de avisos: $e');
    } finally {
      _running = false;
      if (_again) {
        _again = false;
        unawaited(recover());
      }
    }
  }
}
