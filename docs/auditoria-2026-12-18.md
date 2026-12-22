# Auditoría de la app Calendario — 2026-12-18

> Auditoría de solo lectura (código, tests, configuración, seguridad y documentación).
> No se ha modificado código ni se ha desplegado nada. Este informe no se ha commiteado.

## 1. Resumen ejecutivo

**Estado general: app avanzada y seria en persistencia/recuperación, pero con dos problemas
serios que hay que cerrar antes de publicar: (1) dos tests rojos en la edición de turnos y
(2) la documentación/privacidad describe un backend (Firebase, notas *no* sincronizadas)
que ya no es el que usa la app (Supabase, notas *sí* compartidas, sync automática en tiempo real).**

Lo bueno:

- `flutter analyze`: **0 errores, 0 warnings**, 187 avisos *info* de estilo.
- Suite de tests amplia y bien orientada a riesgos reales (persistencia atómica, restauración
  de backups con journal, recuperación sin arrancar la app, merges de sincronización):
  **135 verdes, 2 fallos, 1 omitido** (138 casos en total).
- El tratamiento de backup/restauración (journal SQLite + manifiesto externo con checksums,
  recuperación ante corte a mitad) es de lo más sólido del proyecto y está muy probado.
- Las migraciones de Supabase (RLS, invitaciones en esquema `private`, RPCs con control de
  revisión optimista) y las reglas de Firestore están escritas con criterio.
- No se han encontrado claves privadas, tokens ni ficheros de firma versionados.

Lo peor:

- Editar/mover un turno (`updateItem`) **falla de forma reproducible** en los tests de
  persistencia: colisión `UNIQUE constraint failed: sync_outbox.sync_key`.
- `privacy-policy.md`, la política *dentro* de la app, el README y varias guías afirman que
  las notas **no** se sincronizan y que la sync es **manual** vía Firebase. El código actual
  usa **Supabase**, comparte también las notas y reanuda la sincronización automática
  (Realtime + debounce) al arrancar si hay vinculación.
- No hay puerta de CI: el único workflow (GitHub Pages) compila la web en cada push pero
  **no ejecuta `analyze` ni tests**, así que los 2 fallos no bloquearían un despliegue.

## 2. Alcance, método y entorno

| | |
|---|---|
| Repo / commit | `jmsandamil/calendario`, `c7eac67` (2026-11-18) — `main` y `migracion-riverpod` apuntan al mismo commit |
| Rama auditada | `main` (working tree limpio tras la auditoría) |
| Entorno de la auditoría | dev-stack (Linux), Flutter 3.47.7 / Dart 3.13.5 en `/opt/flutter` |
| Comandos ejecutados | `flutter pub get`, `flutter analyze`, `flutter test`, `flutter pub outdated`, `dart format --set-exit-if-changed` (solo comprobación), greps de inventario/TODO/secretos, revisión manual de reglas/migraciones/manifests y de los 16 `.md` |
| **No** ejecutado | builds de APK/iOS/web/Wasm, emulador/dispositivo, pruebas con los backends desplegados, pentest, verificación en consolas (Firebase/Supabase/AdMob) |

Los builds que cita `docs/progress-fases-3-a-6.md` (Android debug y web JS correctos en su
momento) **no se han repetido hoy**; se tratan como evidencia histórica, no actual.

### Inventario

- 418 ficheros versionados; 192 Dart; `lib/` ≈ 29.4k líneas, `lib+test+integration_test` ≈ 34.3k.
- `lib/app/modules/`: notas (16 ficheros), home (15), ajustes (11), ayuda (9), sync (5),
  crearTurno (5), crearCuadrante (5), recovery (4), informes (2), rewards (2)…
- Tests: 29 ficheros en `test/` + 2 de integración + `test_driver`. Sin herramienta de
  cobertura configurada (no hay `%` medido: desconocido).
- Ficheros Dart más grandes: `home_view.dart` (1210), `informes_view.dart` (1119),
  `calendarDatabase.dart` (1048), `calendar_agenda_view.dart` (910),
  `supabase_sync_service.dart` (879), `turno_form_view.dart` (799).

## 3. Hallazgos de código

### 🔴 H1 — `updateItem` rompe al editar/mover turnos (tests en rojo)

- Reproducción hoy: `test/persistence_integration_test.dart` —
  *“crea, lee, edita y elimina turnos…”* y *“mover una ocurrencia conserva su ID…”* fallan con
  `SqfliteFfiException … UNIQUE constraint failed: sync_outbox.sync_key` al llamar a
  `updateItem` (`lib/app/data/local/calendarDatabase.dart:509`).
- Causa probable (a confirmar en el fix): `updateItem` implementa la edición como
  **DELETE + INSERT re‑usando el mismo `syncKey`** (líneas 529‑552). Los triggers de la propia
  tabla (líneas 216‑244) insertan en `sync_outbox` (columna `sync_key` UNIQUE, líneas 197‑203)
  tanto en el DELETE como en el INSERT posterior, y la segunda inserción colisiona.
  Contraste: las notas usan un `UPDATE` real (`taskDatabase.dart:330`) y sus tests pasan.
  Además, la vía de respaldo de `updateItem` (líneas 520‑536) borra **todas** las filas del
  mismo día+cuadrante si no viene `id`, un riesgo de diseño para días con varios turnos.
- Impacto: es el flujo de editar/mover una ocurrencia del calendario. Solo está probado vía
  FFI en Linux; falta confirmar en dispositivo, pero el mecanismo es SQLite puro (triggers),
  no específico de FFI.
- Dirección de arreglo (no aplicada): `UPDATE` en sitio conservando `id`/`syncKey` como en
  notas, o resolver la fila de outbox dentro de la misma transacción. Añadir regresión.

### 🟠 M1 — Deuda de formato y lints (187 *info*, 0 *warnings*)

- Por regla: `use_super_parameters` 34, `prefer_const_constructors` 29,
  `prefer_interpolation_to_compose_strings` 27, `file_names` 26 (p. ej. `alarmTile.dart`,
  `tutorialAddTask.dart`, `dateUtils.dart`), `constant_identifier_names` 14,
  `curly_braces_in_flow_control_structures` 11, **`use_build_context_synchronously` 9**
  (riesgo real si el widget se desmonta tras el `await`), `avoid_print` 6.
- `dart format --set-exit-if-changed`: **88 de 191 ficheros** cambiarían con el formateador
  actual (deriva frente al estilo con el que se formateó el código).
- Ficheros con más avisos: `informes_view.dart` (20), `home_view.dart` (13), `sync_view.dart` (12).

### 🟠 M2 — Código muerto y duplicado

- `lib/app/data/local/previusTaskDatabase.dart` (`PreviusDbProvider`, 128 líneas, ruta
  hardcodeada `/sdcard/Documents/...`) y `lib/config/util/backup_restore.dart` (clase `Backup`
  con la mayoría de los `print` y de las peticiones de permisos legacy) **no los importa nadie**.
- Dos servicios de notificaciones conviven (`Notifications` y `NotificacionesService`); el propio
  plan en `docs/superpowers/plans/2026-11-14-calendario-persistencia.md` ya dictaminó que ambos
  tienen responsabilidades distintas y difirió su unificación — deuda reconocida, sigue abierta.
- La infraestructura de sync (outbox + triggers + meta) está duplicada casi literal en
  `calendarDatabase.dart` y `taskDatabase.dart`.
- `timezone` se importa en `notificaciones_service.dart` sin ser dependencia directa
  (`depend_on_referenced_packages`): funciona vía transitiva de `flutter_local_notifications`,
  frágil ante una subida de esa librería.

### 🟡 Observaciones menores de código

- ~61 llamadas `print`/`debugPrint` en `lib/`, muy concentradas en ads, backup y DB
  (incl. un `ignore: avoid_print` ×4 en Supabase). El paquete `logger` está declarado y se usa
  solo en la consola de logs interna.
- 11 bloques `catch (_)` que tragan el error sin log (aceptable en algunos puntos de
  notificaciones; revisables caso a caso).
- Solo 5 TODO/FIXME en todo el repo (bien): temas, un icono y un enlace remoto pendiente.
- i18n a medias: existe `LocalizationService` propio (es/en/ar) pero la gran mayoría de textos
  UI están hardcodeados en español (187 `Text('…')` aprox.) y hay `Locale('es_ES')` fijado en
  varios sitios (`table_calendar.dart:221`, `add_cuadrante_view.dart:282,316`). Sin ARB/gen‑l10n.
- Accesibilidad: `Semantics` solo en 2 ficheros; el propio roadmap (fase 6) la deja pendiente.

## 4. Tests

- Hoy: **135 pasan, 2 fallan (H1), 1 omitido** (el omitido es el stub web de manifest, por diseño).
- Fortaleza: la cobertura se concentra donde duele — persistencia atómica y migraciones SQLite
  (23 casos en `persistence_integration_test.dart`), recuperación/manifest/replay (~40 casos),
  motor de rotación, informes/salario, merge de sync y outbox.
- Debilidades: sin cobertura medida; UI fina (p. ej. `sync_view_test` = 1 caso, `widget_test`
  = 2 casos de `HexColor`, home ≈ 5); `supabase_sync_service.dart` (879 líneas) sin tests de
  integración contra backend simulado; los 2 `integration_test` son solo de recovery y **no se
  han ejecutado** en esta auditoría (requieren dispositivo/Chrome).
- Los documentos de progreso citan “130 pruebas pasaron, exit 0” (2026‑11‑16): cierto entonces;
  hoy la suite tiene 138 casos y 2 rojos — el documento no está actualizado (ver §7).

## 5. Dependencias y CI

- `flutter pub outdated`: **83 dependencias bloqueadas en el lockfile por debajo de la versión
  resoluble** y 8 *constraints* por debajo de lo resoluble. Subidas mayores pendientes en
  directas: `flutter_lints` 3→6, `flutter_local_notifications` 22→23, `flutter_slidable` 4→5,
  `cross_file` 0.3→0.4. El resto son parches/minor resolubles con `flutter pub upgrade`.
- `modal_bottom_sheet` viene de un repo Git externo con ref `3.0.0-pre+1-…` y el comentario
  *“TODO pendiente de buscar otra opción estable”*: dependencia no‑pub, pre‑release y con un
  único mantenedor — riesgo de cadena de suministro/reproducibilidad.
- CI: un solo workflow, `.github/workflows/deploy-pwa.yml` (push a `main`/`migracion-riverpod`
  → build web → GitHub Pages). **No ejecuta `flutter analyze` ni `flutter test`**, usa
  `channel: stable` sin fijar versión de Flutter (sin FVM/`.tool-versions`) y acciones v3/v4.
  No existe CI en Forgejo (`.forgejo/` ausente) pese a ser el remoto canónico, ni Dependabot/
  Renovate. Existen ramas muertas: `master` (2023, 247 commits por detrás), `respaldo-popup-…`
  (113) y `actualizar-apis-obsoletas` (38), todas ya contenidas en `main`.

## 6. Plataformas, configuración y seguridad

### Fortalezas

- Sin claves privadas ni tokens en escaneo por patrones; `.env`, `key.properties` y `*.jks`
  están en `.gitignore` y no están versionados. Las claves de cliente (Firebase/Supabase
  *publishable*) versionadas son configuración pública por diseño — aun así conviene
  restringir la API key de Google por app y no subir **nunca** una `service_role` key.
- Supabase (5 migraciones, ~889 líneas): RLS en todas las tablas públicas, invitaciones con
  hash en esquema `private` sin acceso directo, funciones `SECURITY DEFINER` con
  `search_path=''`, RPCs de escritura con revisión esperada (`sync_conflict`) y grants solo a
  `authenticated`. Papel sólido; **no** se ha probado contra el proyecto desplegado.
- `firestore.rules`: sin ningún `allow …: if true`, `list` denegado, variables de
  pertenencia/propietario e invitación comprobadas, tope de 10 miembros. Ojo: hoy ningún
  código de la app lo usa (ver §7) — sería configuración huérfana si se desplegara.
- Android: `compileSdk 37 / targetSdk 36 / minSdk 24`, Java 17, firma release por
  `key.properties` (no versionado). iOS: AdMob + 50 ítems SKAdNetwork presentes.

### Riesgos / bloqueos de publicación

- **AdMob con IDs oficiales de prueba** en Android e iOS (app‑id y las 8 unidades de anuncios;
  el código lo dice: *“Sustituir al publicar”*). No monetiza ni sirve para validar ingresos;
  falta además la configuración de consentimiento EEE que la propia política marca pendiente.
- **Permisos legacy de almacenamiento** en Android (`READ/WRITE_EXTERNAL_STORAGE` +
  `requestLegacyExternalStorage="true"`): su único uso está en el código muerto de §M2.
  Riesgo en la revisión de Play; eliminables junto con ese código.
- **macOS release sin entitlement de red**: `Release.entitlements` solo tiene
  `app-sandbox`; falta `com.apple.security.network.client`, que en sandbox es necesario para
  que la sync/ads/fuentes funcionen en release (en debug hay `network.server`, propio del
  servicio de depuración). Si macOS no es plataforma objetivo, documentarlo; si lo es, es un bug.
- Windows/Linux: existen runners de plantilla, pero `firebase_options.dart` lanza
  `UnsupportedError` en ambas (el arranque lo captura y sigue en local). No hay matriz de
  plataformas soportadas en ningún documento.
- iOS sin ninguna clave `*UsageDescription` (hoy no se usan cámara/fotos/micrófono: coherente,
  pero cualquier plugin futuro que lo pida chocará con un rechazo en App Store) y sin
  `ITSAppUsesNonExemptEncryption` (pregunta obligatoria en cada subida).
- Web/PWA: `web/manifest.json` conserva la descripción de plantilla *“A new Flutter calendar
  with Getx”* (GetX ya no se usa); `sqlite3.wasm` (731 KB) y `sqflite_sw.js` versionados en
  `web/`. La limitación Wasm por `get_storage` (`dart:html`) está documentada internamente.
- Fuentes en runtime (`google_fonts`) y miniaturas/iframe de YouTube en Ayuda: descargan de
  terceros en tiempo de ejecución (impacto en privacidad/offline no documentado).
- Higiene de repo: `.gradle/` (8 artefactos de Gradle 6.8) y `local.properties` **versionados**;
  4× `pubspec.yaml.backup_20261022_*` versionados porque el patrón de `.gitignore` (`*.bak*`)
  no casa con `.backup_…`. Tres GIF en `assets/other/` suman ~5.9 MB. Sin `LICENSE`,
  `CHANGELOG.md` ni `SECURITY.md`.

## 7. Auditoría de documentación

### Lo que hay (y está bien)

- Raíz: `README` (84 l.), `CONTRIBUTING` (63), `AGENTS` (47), `privacy-policy` (77) +
  `cspell.json` (diccionario amplio es/en).
- `docs/`: setup de Firebase, roadmap y progreso de fases 3‑6 (documento honesto: admite qué
  no está desplegado ni probado en dispositivo), plan de prueba en móvil, nota UX, y
  `docs/superpowers/` (2 specs + 3 planes + progreso, 2026‑11‑14/15).
- Todos los enlaces relativos entre `.md` resuelven (sin enlaces rotos internos).

### Desactualizado o contradictorio (verificado contra el código)

1. **Backend de sync: la documentación dice Firebase, el código usa Supabase**
   (`docs/firebase-sync-setup.md` entera; `README.md:13,22,76‑78`; fase 5 del progreso).
   En `lib/` no hay import de `firebase_auth` ni `cloud_firestore` — solo `firebase_core` y
   `firebase_messaging` (`main.dart:88`, `cloud_messaging_utils.dart`). La pantalla de sync es
   100 % `SupabaseSyncService`.
2. **«Las notas no se sincronizan» es falso hoy**: `sync_view.dart:434` dice al usuario que se
   compartirán turnos **y notas**; existe la tabla `shared_calendar_notes` y su RPC. Lo repiten
   `README.md:13`, `privacy-policy.md:29,44`, la política in‑app (líneas 15,18‑20,32),
   `docs/PRUEBA-MOVIL-FASES-3-A-6.md` (paso 7 de fase 5) y la fase 5 del progreso.
3. **«Sincronización manual» es falso hoy**: `main.dart:106` reanuda al arrancar
   (`startIfLinked`) y el servicio abre Realtime con debounce de 650 ms
   (`supabase_sync_service.dart:601‑679`); la UI lo describe como automático
   (`sync_view.dart:543`). La política de privacidad («se inicia desde la pantalla») queda torcida.
4. **Rama activa**: README/CONTRIBUTING dicen que el desarrollo va por `migracion-riverpod`.
   Hoy `main` ≡ `migracion-riverpod` (mismo commit) y el workflow publica desde ambas; el
   README (línea 62) solo menciona la segunda. Falta decir cuál es la rama de trabajo *ahora*.
5. **Planes/progreso fosilizados**: el plan `2026-11-14-recuperacion-accesible` conserva
   **39 checkboxes sin marcar** pese a que la funcionalidad está implementada y probada;
   los docs de progreso afirman «130 pruebas, exit 0» y citan workspaces locales
   (`~/Desktop/Calendario-riverpod`, `/Users/imac/.codex/worktrees/…`) ya no válidos para
   quien clone de Forgejo. Son históricos honestos, pero nadie los marcó como cerrados.
6. **Doble política de privacidad divergente**: el `.md` (77 l.) y la página in‑app (~55 l.,
   `privacy_policy_page.dart`) son dos copias manuales, ambas con la identidad legal
   «pendiente de completar». Con el cambio a Supabase **ninguna** menciona al nuevo proveedor
   como responsable de tratamiento, ni que las notas compartidas salen del dispositivo.
7. **Requisitos vagos**: README dice «Flutter/Dart compatibles» sin versión probada; el CI usa
   `stable` flotante; no consta la incompatibilidad Xcode 14.3/Flutter 3.47.7 que sí anota el
   progreso. Sin instrucciones de clonado ni mención alguna a Forgejo en los docs (el remoto
   canónico), y el flujo de PR de CONTRIBUTING no dice en qué forge se abre.

### Lo que falta por completo

| Tema | Estado |
|---|---|
| Runbook de Supabase (crear proyecto, aplicar migraciones en orden, activar Realtime, Auth por email, probar RLS con 2 usuarios, rollback) | ❌ No existe; solo hay uno de Firebase |
| Arquitectura y modelo de datos (2 BD SQLite, esquema/versiones, outbox+triggers, revisiones y resolución de conflictos, formato backup v1) | ❌ Solo fragmentos en planes `superpowers/` |
| Checklist de release/publicación (versionado `3.0.2+53`, firma Android, Xcode/iOS, AdMob real + consentimiento EEE, identidad legal en privacidad) | ❌ Disperso en notas de progreso |
| Matriz de plataformas soportadas y limitaciones (web/Wasm, macOS, Windows/Linux) | ❌ |
| Inventario de configuración: qué es público (publishable key) vs secreto (service_role, claves de firma) | ❌ CONTRIBUTING dice solo «no subas secretos» a secas |
| `CHANGELOG.md`, `LICENSE`, `SECURITY.md` (canal de reporte) | ❌ |
| Troubleshooting (permiso‑denied, sync atascada, recuperación de diario corrupto…) | ⚠️ Muy parcial |
| Accesibilidad (auditoría fase 6 prometida en roadmap) | ❌ Sin documento de resultados |

**Veredicto documental: hay buena cantidad y franqueza en los documentos de trabajo, pero la
documentación “de cara al usuario/publicación” (README, privacidad ×2, setup de sync, guía de
prueba) está desfasada respecto al producto actual en lo más sensible: proveedor de datos,
qué datos salen del móvil y cuándo.** Es el punto nº 1 a corregir antes de publicar.

## 8. Plan de acción recomendado (sin aplicar)

**P0 — antes de cualquier publicación**
1. Arreglar H1 (`updateItem` → UPDATE real) y dejar la suite en verde; ejecutar también
   `integration_test` en dispositivo/Chrome.
2. Rehacer privacidad (`.md` + in‑app, idealmente una única fuente) con Supabase como
   proveedor, notas compartidas incluidas, sync automática tras vincular; completar identidad
   legal. Actualizar README y la guía de prueba con el mismo texto.

**P1 — fiabilidad del proceso**
3. CI en Forgejo/GitHub que corra `flutter analyze` + `flutter test` en cada push/PR y bloquee
   el despliegue PWA si fallan; fijar versión de Flutter (FVM o `flutter-version` en workflow).
4. Escribir `docs/supabase-sync-setup.md` (o renombrar el actual) y declarar oficialmente el
   destino de Firebase: mensajería sí, Auth/Firestore‑sync no (retirar o archivar
   `firestore.rules` para que nadie lo despliegue por error).
5. Checklist de release: IDs AdMob reales vía `--dart-define`, consentimiento EEE probado,
   permisos legacy fuera, entitlement de red de macOS si aplica.

**P2 — deuda y limpieza**
6. `flutter pub upgrade` (83 parches) + rama para mayores (`flutter_lints` 6,
   `flutter_local_notifications` 23, `flutter_slidable` 5); sustituir el `modal_bottom_sheet`
   de Git o fijarlo con checksum; Dependabot/Renovate.
7. Borrar código muerto (`previusTaskDatabase`, `backup_restore`), desversionar `.gradle/`,
   `local.properties` y los 4 `pubspec.yaml.backup_*` (y corregir `.gitignore`).
8. Pasada única de `dart format` + limpieza de las 187 *info* (o subir `flutter_lints` y
   asumir el nuevo conjunto de reglas de una vez).

**P3 — evolución**
9. Partir los ficheros >800 líneas, compartir la infra de outbox entre ambas BD, unificar la
   inicialización de notificaciones según el dictamen ya documentado, medir cobertura en CI,
   cerrar documentalmente los planes `superpowers/` y añadir `CHANGELOG`/`LICENSE`/`SECURITY`.

## 9. Limitaciones de esta auditoría

Revisión estática + tests locales (FFI) en Linux. No se ha tocado ningún backend desplegado,
no se han ejecutado builds de las plataformas ni la app en dispositivo/emulador, y el estado
real de Firebase/Supabase/AdMob solo puede confirmarse en sus consolas. El bug H1 debería
confirmarse en el rehacer el fix; el resto de hallazgos citan fichero y línea verificables.
</content>
