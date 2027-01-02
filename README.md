# Calendario (Flutter, Riverpod)

Aplicación de calendario y gestión de turnos/cuadrantes para uso personal y compartido, desarrollada en **Flutter**. La rama activa de este repositorio es **`migracion-riverpod`** (versión 3.x).

> Nota: el nombre del paquete en `pubspec.yaml` es `calendario2` por motivos históricos, pero el proyecto corresponde a la evolución actual basada en Riverpod.

## Funcionalidades principales

- Calendario y vistas de agenda para consultar días, turnos y notas.
- Gestión de **turnos** y **cuadrantes** (creación/edición y asignación).
- Notas asociadas al calendario y utilidades de productividad (p. ej. apertura de ubicaciones en Google Maps cuando aplica).
- **Recuperación y copias de seguridad** locales (manifest/almacenamiento de recuperación y pruebas de integración asociadas).
- [Calendarios compartidos en Android y PWA](docs/calendarios-compartidos.md) con Supabase, grupos, permisos por acción, vínculos de cuadrantes, papelera y acceso opcional sin conexión.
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

## Uso sin conexión y gestión de notas

- En **Mis calendarios**, la selección de calendarios visibles se conserva en el dispositivo para la cuenta activa. Ocultar un calendario solo cambia la vista. Los permisos se siguen gestionando por separado.
- Los turnos compartidos conservan el color de cada día. En el dispositivo invitado se añaden los tipos que faltan al catálogo local, sin duplicar las fechas.
- Las vistas de calendario distinguen notas y turnos compartidos. Si el día no tiene espacio, pulsa la celda con el contador `+N` para consultar el detalle.
- En **Notas → ⋮ → Editar varias notas**, selecciona las notas locales, elige el estado o destacado y revisa la selección antes de aplicar. **Deshacer** está disponible durante ocho segundos tras editar. Se cancela si se detectan cambios posteriores.
- **Notas → ⋮ → Papelera** recupera una copia con identidad nueva, sin el vínculo anterior al calendario del sistema. La papelera es local, está separada por cuenta y queda fuera de la copia JSON. No se vacía automáticamente. Borrar el almacenamiento de la app o del navegador puede eliminarla.
- La exportación ICS con avisos incluye alarmas para las notas que las tengan configuradas. Su entrega depende del calendario de destino.

## Comprobaciones antes de publicar

1. Con datos de prueba, ocultar un calendario, abrir sin conexión y comprobar mes, semana y detalle. Reconectar y verificar las notas y turnos de dos calendarios.
2. En Android, comprobar el widget al volver del segundo plano, las repeticiones y los avisos después de reiniciar. Medir memoria y fluidez en el dispositivo.
3. En la PWA instalada, probar **Más tarde** y **Actualizar** entre dos despliegues. Cerrar las otras ventanas antes de actualizar. Las animaciones se almacenan bajo demanda y tienen alternativa estática sin red.
4. Tras compilar la web y ejecutar `python3 tool/prepare_pwa.py`, ejecutar `node tool/test_pwa_worker.mjs` para validar la caché y el bloqueo de actualización con varias ventanas.

## Agenda, recuperación y avisos opcionales

- En Agenda se puede deshacer una edición, traslado o eliminación de turno durante ocho segundos. El detalle del día también admite deshacer la eliminación. Si ya cambió el registro o se sincronizó el borrado, vuelve a revisar la agenda.
- En el detalle del día pulsa **Editar solo esta fecha** junto a una repetición. El título y el texto se personalizan en la agenda local. La serie sigue determinando horarios, avisos y widgets. El cambio por fecha se conserva en la papelera, pero no se sincroniza ni se incluye en el JSON general.
- En **Notas → ⋮ → Papelera** puedes exportar un JSON de consulta con datos personales o eliminar definitivamente las copias visibles tras confirmar. El exportado de la papelera no se importa como copia general.
- La PWA revisa actualizaciones al volver a primer plano o recuperar conexión, con un mínimo de 15 minutos entre comprobaciones adicionales. Si al abrir el inicio el navegador estima que se ha usado al menos el 85 % de la cuota, ofrece abrir Copia de seguridad.
- Los avisos de novedades web se habilitan por dispositivo solo con configuración de servidor. Consulta [validación y configuración](docs/nueve-fases.md).

## Añadir desde el calendario

En el día, la semana y la agenda usa **Añadir turno** o **Añadir nota**. El campo **Guardar en** muestra la agenda del dispositivo y, cuando hay acceso, los calendarios en línea editables. La X de la izquierda cierra el borrador y **Añadir**, a la derecha, confirma la operación.

Para un turno, selecciona una plantilla o define los datos solo para ese día. **Crear tipo de turno** sirve para preparar una plantilla reutilizable. Se conserva el nombre interno «Turnos sueltos» para los turnos manuales del dispositivo, incluidos los antiguos. Consulta [Calendarios compartidos](docs/calendarios-compartidos.md) para ver qué datos se comparten.

En las notas de la agenda del dispositivo, **Repetir** permite programar una serie diaria, semanal, mensual o anual. Si eliges un calendario en línea se guarda una única fecha. Después de guardar, la agenda selecciona la fecha de inicio. Al añadir turnos se comprueban los cruces de horario con los días contiguos. En línea se usan los turnos visibles ya cargados del destino, por lo que un calendario oculto o una carga incompleta pueden dejar cruces sin detectar.

En la PWA, **Más tarde** aplaza el aviso de esa actualización mientras siga abierta la sesión de la página. Otra versión pendiente puede mostrar un aviso nuevo. Para validar el comportamiento ejecuta `node tool/test_pwa_client.mjs`.

## Planificador

[Guía de uso, datos locales y servicios opcionales](docs/planificador.md)

## Migración desde Google Calendar

[Importar ZIP e ICS, convertir turnos, revisar cambios y deshacer lotes](docs/migracion-google.md)

### Navegación y edición en el calendario

En Android y la PWA, mantén pulsado un día para añadir una nota o un turno, pintar varios turnos locales, copiar un turno o mover una nota local simple. El mismo menú permite desactivar el desplazamiento vertical. Consulta la [guía de TableCalendar y pruebas en móvil](docs/tablecalendar.md).

### Edición y planificación

La [guía de mejoras de agenda](docs/agenda-15.md) recoge los controles de edición, la protección de la PWA y las comprobaciones pendientes en dispositivos. Los cambios no requieren migrar el almacenamiento.

### Reconocer cuadrantes

Abre el escáner de **Cuadrantes** para leer una foto o documento, elegir una fila y revisar la rotación antes de importarla. Para fotos, puedes ajustar la cuadrícula, elegir una fila y leer códigos o colores. Puedes unir periodos consecutivos, comparar rotaciones y revisar las diferencias antes de importar. Si falta o sobra una celda, toca la primera fecha afectada para ajustar el resto de la fila. Consulta la [guía del lector](docs/lector-cuadrantes.md) y prueba el [PDF de ejemplo](docs/cuadrante-ejemplo.pdf).

## Comprobación visual en Android y PWA

- En un calendario de prueba, mantén pulsado un día, abre el alta de turno y después la de nota. Comprueba la fecha y el destino con el teclado abierto. Cancela y verifica que se conserva el día seleccionado.
- En el Planificador móvil, abre el selector de secciones y entra en Avisos. En Informes, cambia el periodo y comprueba las opciones de PDF y CSV.
- En Ayuda, recorre la bienvenida con texto grande y movimiento reducido. Las demostraciones se reproducen bajo demanda. Preparar correo abre un borrador que el usuario puede revisar o cancelar.
- En la PWA del iPhone, comprueba los márgenes superior e inferior al abrir y cerrar las ventanas. En Android, alterna el tema del sistema y revisa el contraste de los widgets de calendario y notas.
- Para probar restauraciones, usa un perfil desechable y una copia de prueba.

### Edición, sincronización y accesibilidad

- Al salir de un alta rápida con cambios, elige Seguir editando o Descartar. El aviso de actualización de la PWA se oculta durante la edición y reaparece al cerrar el último editor.
- Toca o arrastra la barra de la agenda para expandirla y contraerla. Con movimiento reducido el cambio por toque es inmediato.
- En Revisar cambios, selecciona una copia por conflicto. Toca otra vez la opción elegida para dejarla pendiente. Solo Aplicar selección envía las decisiones.
- En Ajustar foto, elige una esquina tocándola o desde el selector y usa las flechas para afinar el recorte píxel a píxel.
- En el widget mensual Android, el punto indica el primer turno, festivo o presencia de notas, por ese orden. El número adicional cuenta los demás turnos, el festivo y la presencia de notas. Varias notas cuentan como una sola marca.

Para regenerar las diez capturas locales de prueba con datos ficticios en `build/design`, ejecuta `flutter test --no-pub --update-goldens test/design_preview.dart`. La prueba del panel usa una lista simulada con 1000 entradas. Verifica los gestos y la creación bajo demanda de las filas. La medición de fotogramas requiere un dispositivo real.

En la agenda, pulsa los tres puntos de un turno para editarlo, moverlo, duplicarlo, intercambiarlo, repetirlo o eliminarlo. La eliminación requiere confirmación. La vista previa de una nota permanece abierta hasta que la cierres.
