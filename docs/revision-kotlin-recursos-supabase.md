# Calendario · revisión de Kotlin, recursos y Supabase

Base de la revisión 510487a. Flutter 3.50.3. Sin cambio de versión, datos ni esquema.

## Android

Se sustituye la aplicación manual del plugin de Kotlin por la integración de AGP. La versión declarada pasa de 2.4.0 a 2.4.21. Gradle verificó que la tarea de compilación de la app usa el plugin 2.4.21 y JVM 17. El módulo ya no añade sus fuentes Kotlin como Java. Se retira el ajuste global de kotlinOptions y el de flutter_timezone, ausente de las dependencias.

La comprobación se limita a `./gradlew :app:compileDebugKotlin` desde android, con la configuración local de Flutter. No empaqueta ni instala la app. Queda planificar la actualización conjunta de Gradle 9.3.1 y AGP 9.1.1 y la migración de las extensiones que necesitan la API anterior de Gradle. Se conserva android.newDsl=false por compatibilidad. Ver la [guía de Kotlin integrado](https://developer.android.com/build/migrate-to-built-in-kotlin).

## Recursos

Tres muestras de dumpsys meminfo del proceso anterior en el M2007J22G durante las pruebas del usuario. TOTAL de 483099, 479903 y 476005 KiB, con unos 157000 KiB de intercambio incluidos y 46699 KiB de gráficos. Se observaron seis WebViews en la última muestra. La muestra de dumpsys cpuinfo indicaba 3,4 % de CPU. No hay una serie controlada para diagnosticar fugas o extrapolar autonomía.

Gfxinfo registró 73 de 3525 fotogramas lentos (2,07 %), mediana de 8 ms, p95 de 18 ms y p99 de 36 ms. No representa todos los fotogramas internos de Flutter. Repetir el mismo recorrido en perfil en un dispositivo de ensayo, comparando memoria retenida tras abrir y cerrar anuncios y vídeos, cambios de mes y diez minutos en reposo.

- El calendario reutiliza el índice local cuando no hay que combinar ni ocultar datos. En el caso mixto copia las listas de días que reciben eventos. La prueba de 3650 días y 100 iteraciones evitó 365000 copias de listas en el caso local. En una ejecución sintética de Flutter test la mediana de tres series fue de 18636 µs para la copia y 2 µs para devolver la referencia. Solo se midió esa operación, sin composición gráfica ni lectura de SQLite.
- El filtrado de eventos compartidos usa un conjunto de calendarios visibles en lugar de buscar cada calendario por cada evento.
- El temporizador de espacios deja de consultar cada minuto cuando la app queda oculta. Al reanudar se solicita una actualización. La prueba usa diez minutos simulados. No suspende la cola local ni las alarmas. No se modifican la paginación ni los filtros de acceso.

## Supabase · revisión del repositorio

Se revisaron las seis migraciones, la configuración publicada, la sesión y la sincronización. No se ejecutó SQL de modificación. La referencia de la app se cambió en 7c2820a. El proyecto antiguo inactivo no sirve para validar el actual.

| Prioridad | Evidencia local y acción recomendada |
|---|---|
| Alta | Revisar la visibilidad de miembros heredados. La política de lectura en shared_calendar_members utiliza is_calendar_member, cuyo significado ahora incluye lectores. La lista de espacios reserva los identificadores de miembros al propietario. Confirmar con cuentas de ensayo la privacidad deseada antes de restringir la política. Preservar el recuento y la consulta de pertenencia de currentGroup. |
| Alta | Los miembros heredados reciben nivel de edición aunque se retire un permiso individual. Validar revocación por las tres vías, directa, grupo y pertenencia anterior. La interfaz debe mostrar el permiso efectivo. |
| Media | Los tres manejadores de error de supabase_sync_service.dart registran excepciones completas. Evitar mensajes con datos de sincronización en registros de distribución. Conservar solo operación y categoría de fallo. |
| Media | calendar_audiences, calendar_group_people y calendar_rights se crean en private con acceso directo revocado. Las migraciones no activan RLS en esas tres tablas. Verificar el propietario de las funciones, esquemas expuestos y privilegios efectivos antes de añadir defensa adicional. |
| Media | Confirmar en producción los ajustes de Auth, confirmación de correo, límites de registro e invitación, redirecciones, políticas de Storage y asesores. El registro abierto es una decisión del producto. |

Las migraciones habilitan RLS en las cuatro tablas públicas de calendarios, miembros, turnos y notas. Añaden políticas restrictivas de escritura para editores y comprobaciones de propietario para gestionar permisos. Las funciones de espacios comprueban identidad, usan rutas de búsqueda explícitas y restringen ejecución. La invitación personal expira a las 48 horas y solo se acepta mientras no esté vinculada. En los clientes se identificó la clave publicable, sin coincidencias de claves elevadas en la búsqueda de patrones. El cierre de sesión limpia referencias de la cuenta y conserva la agenda local.

Pendiente de contrastar con producción. Las migraciones describen la intención del código y no acreditan el estado real de las políticas, privilegios o configuración. No reactivar el proyecto anterior. Usar solo metadatos y diagnósticos del proyecto enlazado, sin consultar contenido de notas ni usuarios. Referencia de [permisos y RLS de Supabase](https://supabase.com/docs/guides/database/hardening-data-api).
