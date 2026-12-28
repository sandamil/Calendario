import 'package:calendario2/app/data/local/app_storage.dart';
import 'package:calendario2/app/data/platform_files.dart';
import 'package:calendario2/app/modules/notas/services/ics_service.dart';
import 'package:calendario2/app/modules/notas/services/notificaciones_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('La importación ICS conserva la zona de Android en ambos cambios de hora', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('calendario/widgets');
    var zone = 'Europe/Madrid';
    messenger.setMockMethodCallHandler(channel, (call) async => zone);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      tz.setLocalLocation(tz.UTC);
    });
    await NotificacionesService.instance.actualizarZona();
    for (final date in {'0328': 9, '0329': 8, '1024': 8, '1025': 9}.entries) {
      final result = IcsService.importTasks(
        'BEGIN:VCALENDAR\nBEGIN:VEVENT\nDTSTART;TZID=Europe/Madrid:2026${date.key}T100000\nSUMMARY:Turno\nEND:VEVENT\nEND:VCALENDAR',
      );
      expect(
        DateTime.fromMillisecondsSinceEpoch(
          result.single.startTimeMilliseconds!,
          isUtc: true,
        ).hour,
        date.value,
      );
      expect(tz.local.name, 'Europe/Madrid');
    }
    zone = 'Atlantic/Canary';
    await NotificacionesService.instance.actualizarZona();
    expect(tz.local.name, zone);
  });
  test(
    'Una preferencia existente tiene prioridad sobre el almacén antiguo',
    () async {
      SharedPreferences.setMockInitialValues({'first': 'true'});
      expect(await AppStorage.read(key: 'first'), 'true');
    },
  );
  test('Compartir conserva nombre, formato y bytes del fichero', () async {
    final bytes = Uint8List.fromList([0, 8, 255]);
    for (final entry in {
      'pdf': 'application/pdf',
      'csv': 'text/csv',
      'ics': 'text/calendar',
      'png': 'image/png',
    }.entries) {
      final name = 'calendario.${entry.key}';
      final params = PlatformFiles.attachment(
        bytes,
        name: name,
        mimeType: entry.value,
      );
      expect(params.fileNameOverrides, [name]);
      expect(params.files!.single.mimeType, entry.value);
      expect(await params.files!.single.readAsBytes(), bytes);
    }
  });
}
