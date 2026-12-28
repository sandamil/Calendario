# Dependencias y validación de Calendario

Entorno probado con Flutter 3.50.3 y Dart 3.14.3. La versión de la app sigue en 3.1.0+58. Se mantiene el archivo de bloqueo para que Android y la PWA utilicen las mismas versiones resueltas.

## Persistencia y compatibilidad

- SQLite conserva los nombres de las bases, el esquema y el mecanismo de recuperación. Para verificar una actualización web usa el mismo origen, puerto y ruta antes y después del cambio. Una ventana privada diferente tendrá su propio almacenamiento.
- Se conserva el indicador de bienvenida de instalaciones antiguas. SharedPreferences tiene prioridad. Si falta, se consulta GetStorage en Android y su JSON original en localStorage en la web. No se elimina el original.
- Los recordatorios y el importador ICS inicializan juntos los datos horarios una vez por isolate. La importación no debe reiniciar la zona de Android. Si se rechaza el permiso de notificaciones, la nota queda guardada y el aviso queda pendiente.
- PlatformFiles comparte el manejo de JSON, ICS, PDF, CSV e imágenes. La validación y la restauración de copias permanecen en sus servicios originales.
- Roboto y los iconos Material se incluyen en el paquete. Las interfaces usan material_ui y cupertino_ui. No hace falta descargar fuentes de Google para la interfaz básica.
- Mantener cross_file en la rama 0.3 mientras los selectores y la librería de compartir lo requieran. Evitar forzar restricciones de dependencias indirectas.

## Actualización reproducible

Ejecutar desde la raíz y revisar los cambios del archivo de bloqueo. Cuando cambie sqflite_common_ffi_web, regenerar juntos los dos recursos de SQLite y revisar sus cambios antes de publicarlos.

```sh
flutter pub get
flutter pub outdated
dart run sqflite_common_ffi_web:setup --force
flutter analyze
flutter test
flutter test --platform chrome test/legacy_preferences_browser_test.dart test/recovery/recovery_manifest_web_test.dart test/recovery/recovery_web_runtime_test.dart
flutter build web --release --base-href /Calendario/ --no-web-resources-cdn
python3 tool/prepare_pwa.py
```

Para Android, seleccionar un emulador de pruebas con flutter devices y ejecutar `flutter test -d ID_EMULADOR integration_test/recovery_storage_test.dart`. Esta prueba instala una app de depuración. Para web, ejecutar integration_test/recovery_web_storage_test.dart en un perfil de pruebas aislado. La prueba simula una interrupción de la recuperación y modifica el manifiesto de ese origen.

## Comprobaciones antes de publicar

1. Abrir la compilación anterior en un origen local de pruebas. Crear una nota y un turno identificables. Anotar fecha y hora y exportar una copia JSON.
2. Servir la nueva compilación en ese origen, esperar la instalación del worker y cerrar todas las ventanas de la PWA. Abrirla de nuevo, desconectar la red y recargar. Verificar mes, nota, turno, preferencias e iconos. No borrar los datos del sitio.
3. En un dispositivo de prueba comprobar el permiso denegado y concedido, alarmas exactas y aproximadas, cambio de zona, reinicio y recepción de avisos.
4. Probar la restauración solo en un perfil desechable. Revisar PDF, CSV, ICS e imagen, el formulario de Ayuda con teclado y las acciones deslizables.
5. Con cuentas de ensayo, comprobar sincronización y permisos de calendarios compartidos. Verificar anuncios con unidades de prueba. Estas comprobaciones externas son independientes de las pruebas locales.
