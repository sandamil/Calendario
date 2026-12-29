import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../components/custom_snackbar.dart';
import '../../../data/model/task_model.dart';
import 'recurrence_service.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'calendar_time_zones.dart';

import 'package:timezone/timezone.dart' as tz;

/// Servicio único para todos los recordatorios locales de Calendario.
class NotificacionesService {
  NotificacionesService._();

  static final NotificacionesService instance = NotificacionesService._();

  static const String _channelId = 'calendario_recordatorios_v2';
  static const String _channelName = 'Recordatorios de Calendario';
  static const String _channelDescription =
      'Avisos de notas y turnos programados en Calendario';
  static const String _alarmChannelId = 'calendario_alarmas_v1';
  static const String _alarmChannelName = 'Alarmas de Calendario';
  static const String _alarmChannelDescription =
      'Avisos importantes con sonido y vibración intensos';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _inicializado = false;

  Future<void> inicializar() async {
    if (_inicializado) return;

    CalendarTimeZones.ensureInitialized();
    await actualizarZona();

    if (kIsWeb) {
      _inicializado = true;
      return;
    }

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );

      await androidPlugin.createNotificationChannel(
        AndroidNotificationChannel(
          _alarmChannelId,
          _alarmChannelName,
          description: _alarmChannelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList(const <int>[
            0,
            700,
            300,
            700,
            300,
            1000,
          ]),
          enableLights: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
    }
    _inicializado = true;
  }

  bool _zonaLocal = false;
  Future<void> actualizarZona() async {
    CalendarTimeZones.ensureInitialized();
    _zonaLocal = false;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final zone = await const MethodChannel('calendario/widgets')
          .invokeMethod<String>('zone');
      if (zone != null) {
        tz.setLocalLocation(tz.getLocation(zone));
        _zonaLocal = true;
      }
    } catch (_) {
      _zonaLocal = false;
    }
  }

  static DateTimeComponents? repeticion(
    String regla,
    DateTime fecha,
    DateTime ahora,
  ) {
    final prior = switch (regla) {
      'daily' => DateTime(
        fecha.year,
        fecha.month,
        fecha.day - 1,
        fecha.hour,
        fecha.minute,
        fecha.second,
      ),
      'weekly' => DateTime(
        fecha.year,
        fecha.month,
        fecha.day - 7,
        fecha.hour,
        fecha.minute,
        fecha.second,
      ),
      'monthly' when fecha.day <= 28 => DateTime(
        fecha.year,
        fecha.month - 1,
        fecha.day,
        fecha.hour,
        fecha.minute,
        fecha.second,
      ),
      'yearly' when !(fecha.month == 2 && fecha.day == 29) => DateTime(
        fecha.year - 1,
        fecha.month,
        fecha.day,
        fecha.hour,
        fecha.minute,
        fecha.second,
      ),
      _ => null,
    };
    if (prior == null || prior.isAfter(ahora)) return null;
    return switch (regla) {
      'daily' => DateTimeComponents.time,
      'weekly' => DateTimeComponents.dayOfWeekAndTime,
      'monthly' => DateTimeComponents.dayOfMonthAndTime,
      _ => DateTimeComponents.dateAndTime,
    };
  }

  Future<void> inicializarZonasHorarias() async {
    CalendarTimeZones.ensureInitialized();
  }

  Future<AndroidScheduleMode> _obtenerModoProgramacionAndroid() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (android == null) return AndroidScheduleMode.exactAllowWhileIdle;

    if (await android.areNotificationsEnabled() == false) {
      throw StateError('Las notificaciones de Android están desactivadas.');
    }

    if (await android.canScheduleExactNotifications() == true) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }

    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  final estados = ValueNotifier<Map<int, String>>({});
  void estado(int id, String value) {
    estados.value = {...estados.value, id: value};
  }

  Future<bool> pedirPermiso() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() == true ||
        await android?.requestNotificationsPermission() == true;
  }

  void advertir(String mensaje) {
    CustomSnackBar.messengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(mensaje),
        action: SnackBarAction(
          label: 'Ajustes',
          onPressed: () {
            openAppSettings();
          },
        ),
      ),
    );
  }

  static List<DateTime> proximas(DateTime fecha, String regla, DateTime ahora) {
    if (regla.isEmpty || !RecurrenceService.options.containsKey(regla)) {
      return [if (fecha.isAfter(ahora)) fecha];
    }
    final base = Task(
      startTimeMilliseconds: fecha.millisecondsSinceEpoch,
      recurrence: regla,
    );
    final fechas = <DateTime>[];
    var desde = ahora;
    for (int i = 0; i < 16; i++) {
      final next = RecurrenceService.nextOccurrenceStart(
        base,
        desde.add(const Duration(milliseconds: 1)),
      );
      if (next == null) break;
      fechas.add(next);
      desde = next;
    }
    return fechas;
  }

  Future<void> programarNota({
    required int id,
    required String titulo,
    required String mensaje,
    required DateTime fechaRecordatorio,
    required String modoAviso,
    required String recurrence,
    bool interactivo = false,
  }) async {
    if (kIsWeb) return;
    try {
      final fechas = proximas(fechaRecordatorio, recurrence, DateTime.now());
      if (fechas.isEmpty) {
        await cancelar(id);
        estado(id, 'Vencido');
        if (interactivo) {
          advertir('Nota guardada sin aviso. La hora ya ha pasado.');
        }
        return;
      }
      if (interactivo && !await pedirPermiso()) {
        estado(id, 'Pendiente');
        advertir(
          'Nota guardada sin aviso. Activa las notificaciones en Ajustes.',
        );
        return;
      }
      final modo = await _obtenerModoProgramacionAndroid();
      final repeat =
          _zonaLocal &&
              !(recurrence == 'monthly' && fechaRecordatorio.day > 28) &&
              !(recurrence == 'yearly' &&
                  fechaRecordatorio.month == 2 &&
                  fechaRecordatorio.day == 29)
          ? repeticion(recurrence, fechas.first, DateTime.now())
          : null;
      if (repeat != null) fechas.removeRange(1, fechas.length);
      final requests = await pendientes();
      final previous = [
        for (final r in requests)
          if (r.payload == 'nota:$id' && r.id != id) r.id,
      ]..sort();
      final ids = planNoteIds(
        id,
        fechas.length,
        previous,
        requests.map((r) => r.id).toSet(),
      );
      for (var i = 0; i < fechas.length; i++) {
        final ok = await programar(
          id: ids[i],
          titulo: titulo,
          mensaje: mensaje,
          fechaRecordatorio: fechas[i],
          modoAviso: modoAviso,
          payload: 'nota:$id',
          match: repeat,
        );
        if (!ok) throw StateError('Aviso vencido');
        if (i == 0) {
          estado(
            id,
            modo == AndroidScheduleMode.inexactAllowWhileIdle
                ? 'Aproximado'
                : 'Programado',
          );
        }
      }
      for (final stale in previous.where((old) => !ids.contains(old))) {
        await _plugin.cancel(id: stale);
      }
    } catch (error) {
      estado(id, 'Pendiente');
      if (interactivo) {
        advertir('Nota guardada. Hay avisos pendientes. Revisa los permisos.');
      }
      debugPrint('Aviso pendiente: $error');
    }
  }

  NotificationDetails _detalles({required bool esAlarma}) {
    final channelId = esAlarma ? _alarmChannelId : _channelId;
    final channelName = esAlarma ? _alarmChannelName : _channelName;
    final channelDescription = esAlarma
        ? _alarmChannelDescription
        : _channelDescription;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        icon: 'ic_stat_notification',
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: esAlarma
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        vibrationPattern: esAlarma
            ? Int64List.fromList(const <int>[0, 700, 300, 700, 300, 1000])
            : null,
        autoCancel: true,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: 'default',
      ),
    );
  }

  Future<bool> programar({
    required int id,
    required String titulo,
    required String mensaje,
    required DateTime fechaRecordatorio,
    String? payload,
    DateTimeComponents? match,
    String modoAviso = 'notificacion',
  }) async {
    if (kIsWeb) return false;

    await inicializar();
    await inicializarZonasHorarias();

    if (!fechaRecordatorio.isAfter(DateTime.now())) {
      await cancelar(id);
      return false;
    }

    final fechaZonaHoraria = tz.TZDateTime.from(fechaRecordatorio, tz.local);

    final modo = await _obtenerModoProgramacionAndroid();

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: titulo,
        body: mensaje.isEmpty ? 'Tienes un recordatorio pendiente.' : mensaje,
        scheduledDate: fechaZonaHoraria,
        matchDateTimeComponents: match,
        notificationDetails: _detalles(esAlarma: modoAviso == 'alarma'),
        androidScheduleMode: modo,
        payload: payload ?? 'nota:$id',
      );
      return true;
    } catch (error, stackTrace) {
      debugPrint('[NOTIFICACIONES] Error programando $id: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  Future<bool> programarTurno({
    required int id,
    required String titulo,
    required DateTime inicioTurno,
    required int minutosAntes,
    String modoAviso = 'notificacion',
  }) async {
    final fecha = inicioTurno.subtract(Duration(minutes: minutosAntes));
    return programar(
      id: -id,
      payload: 'turno:$id',
      titulo: 'Turno: $titulo',
      mensaje: minutosAntes == 0
          ? 'Comienza tu turno.'
          : 'Tu turno comienza en $minutosAntes minutos.',
      fechaRecordatorio: fecha,
      modoAviso: modoAviso,
    );
  }

  Future<void> cancelar(int id) async {
    if (kIsWeb) return;
    await inicializar();
    await _plugin.cancel(id: id);
    if (id >= 0) {
      for (final req in await pendientes()) {
        if (req.payload == 'nota:$id') await _plugin.cancel(id: req.id);
      }
    }
  }

  Future<void> cancelarTodas() async {
    if (kIsWeb) return;
    await inicializar();
    await _plugin.cancelAll();
  }

  Future<List<PendingNotificationRequest>> pendientes() async {
    if (kIsWeb) return const <PendingNotificationRequest>[];
    await inicializar();
    return _plugin.pendingNotificationRequests();
  }
}

List<int> planNoteIds(int id, int count, List<int> previous, Set<int> busy) {
  if (count <= 0) return [];
  final ids = [id, ...previous.take(count - 1)];
  var extra = -2000000000;
  while (ids.length < count) {
    if (!busy.contains(extra) && !ids.contains(extra)) ids.add(extra);
    extra++;
  }
  return ids;
}
