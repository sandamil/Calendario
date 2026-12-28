# Calendario (Flutter, Riverpod)

Aplicación de calendario y gestión de turnos/cuadrantes para uso personal y compartido, desarrollada en **Flutter**. La rama activa de este repositorio es **`migracion-riverpod`** (versión 3.x).

> Nota: el nombre del paquete en `pubspec.yaml` es `calendario2` por motivos históricos, pero el proyecto corresponde a la evolución actual basada en Riverpod.

## Funcionalidades principales

- Calendario y vistas de agenda para consultar días, turnos y notas.
- Gestión de **turnos** y **cuadrantes** (creación/edición y asignación).
- Notas asociadas al calendario y utilidades de productividad (p. ej. apertura de ubicaciones en Google Maps cuando aplica).
- **Recuperación y copias de seguridad** locales (manifest/almacenamiento de recuperación y pruebas de integración asociadas).
- [Calendarios compartidos en Android y PWA](docs/calendarios-compartidos.md) con Supabase, grupos, invitaciones personales y permisos de lectura o edición.
- PWA/web con soporte de inicialización específica (p. ej. `sqflite_common_ffi_web`).
- Notificaciones locales y servicios auxiliares (anuncios, temas/ajustes, onboarding/ayuda).

- [Mantenimiento de dependencias y pruebas de actualización](docs/mantenimiento-dependencias.md)

## Stack técnico

- **Flutter** 3.50.3 y Dart 3.14.3 en las pruebas de esta revisión
- **Estado y navegación:** `flutter_riverpod`, `go_router`
- **Persistencia local:** `sqflite` (+ FFI web), `shared_preferences`, `get_storage` (lectura heredada en Android), `path_provider`
- **Backend/sync:** `firebase_core`, `firebase_messaging`, `supabase_flutter`, Cloud Firestore (reglas/índices en el repo)
- **UI/utilidades:** `table_calendar`, `flutter_screenutil`, Roboto local, `material_ui`, `cupertino_ui`, `flutter_local_notifications`, `intl`, `file_picker`, `share_plus`, `pdf`, etc.

## Requisitos

- Flutter/Dart compatibles con `environment.sdk` de `pubspec.yaml`.
- Para Android/iOS: toolchains habituales de Flutter (`Xcode` en macOS para iOS).
- Para funciones de sync: proyecto Firebase configurado y credenciales/ajustes correspondientes (ver `docs/firebase-sync-setup.md`).

## Puesta en marcha

```bash
cd calendario
flutter pub get
```

Ejecutar en desarrollo:

```bash
flutter run            # dispositivo/plataforma por defecto
flutter run -d chrome  # web
```

## Comandos habituales

```bash
flutter analyze
flutter test
flutter test integration_test
dart format .
```

Builds:

```bash
flutter build apk
flutter build ios      # requiere entorno macOS/Xcode configurado
flutter build web --release --base-href /Calendario/ --no-web-resources-cdn
python3 tool/prepare_pwa.py
```

> La PWA se publica en GitHub Pages desde las ramas `main` y `migracion-riverpod` (workflow `.github/workflows/deploy-pwa.yml`) con `--base-href /Calendario/` y copia `app-ads.txt` a `build/web/`.

Para probar sin conexión, sirve `build/web` bajo `/Calendario/` en localhost o HTTPS. Abre la PWA con red, espera a que se active `offline.js`, guarda una nota, cierra las pestañas de Calendario y vuelve a abrirla sin red. La primera descarga necesita conexión. El cambio de versión se activa al cerrar las pestañas anteriores. La caché incluye solo recursos estáticos locales. Las funciones de red requieren conexión.

## Estructura del proyecto (resumen)

- `lib/main.dart`, `lib/app/bootstrap/`: arranque e inicialización.
- `lib/app/modules/`: funcionalidades por módulo (home/calendario, cuadrantes, turnos, ajustes, notas, recuperación, ayuda, sync, etc.).
- `lib/app/data/`: modelos y acceso a datos local/remoto.
- `lib/app/routes/` y uso de `go_router`: navegación.
- `lib/app/controllers/`, `lib/app/services/` (según módulo): lógica y servicios.
- `assets/`: recursos (iconos, imágenes, datos).
- `test/`, `integration_test/`: pruebas (incluye recuperación/almacenamiento).
- `docs/`: planes, specs, progreso y guías (sync Firebase, roadmap/fases, pruebas).
- `firebase.json`, `firestore.rules`, `firestore.indexes.json`, `.firebaserc`: configuración de Firestore/Firebase.

## Configuración de sincronización (Firebase/Supabase)

La agenda local funciona sin conexión. Los calendarios en línea utilizan Supabase y las migraciones de `supabase/migrations`. Consulta la [guía de calendario y validación](docs/calendarios-compartidos.md).

## Notas importantes

- Existen copias/archivos de respaldo históricos en el árbol (p. ej. `.backup_integracion_*`, `*.bak_*`); evita modificarlos salvo necesidad explícita.
- Revisa `analysis_options.yaml` y los lints antes de cambios amplios; el proyecto usa `flutter_lints`.
- Mantén secretos y credenciales fuera del control de versiones.

[Mejoras y pruebas de Android](docs/android-validacion.md)

## Registro abierto temporalmente

Android y PWA permiten crear cuentas, iniciar sesión y recuperar la contraseña sin pasar por Recompensas. La cartera y el historial siguen funcionando. No se guarda un desbloqueo permanente. Para volver a requerir el acceso anterior, compilar ambos clientes con `--dart-define=CALENDARIO_REQUIRE_REWARDS=true` y actualizar los avisos de ayuda y privacidad. El ajuste no afecta a las invitaciones ni a los permisos de calendarios.
