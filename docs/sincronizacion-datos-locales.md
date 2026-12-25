# Sincronización: qué campos viajan y cuáles son locales

Decisión de producto documentada (Bloque B3, diciembre 2026). La
sincronización usa Supabase (tablas `shared_calendars`,
`shared_calendar_members`, `shared_calendar_shifts`,
`shared_calendar_notes`, acceso por RLS y RPCs de guardado/borrado con
revisión optimista). Esta tabla describe el comportamiento **actual**
verificado en el código; cambiarla exige migración de esquema en el
backend, que **no** se aplica sin autorización expresa.

| Campo de la nota | ¿Se sincroniza? | Motivo / comportamiento |
|---|---|---|
| Título, contenido, ubicación (texto), fechas, importante, modo de notificación | Sí | Es el contenido compartido del calendario. |
| Turnos (fecha, título, descripción, horas, color, cuadrante) | Sí | Es el contenido compartido del cuadrante. |
| Categorías (+ orden personalizado) | **No (local)** | Organización personal en cada dispositivo. Al aplicar una nota remota se conservan las categorías locales existentes; nunca desaparecen por sincronizar. Las categorías *manuales* de una nota importada tampoco se sobrescriben al reimportar. |
| Estado completada/pendiente | **No (local)** | Pendiente personal de cada usuario. Se conserva al aplicar versiones remotas. |
| Recurrencia | **No (local)** | Expansión local en el dispositivo. Se conserva al aplicar versiones remotas. |
| Coordenadas de la ubicación (lat/lng) | **No (local)** | El texto de ubicación sí viaja; las coordenadas se quedan en el dispositivo y se conservan al aplicar versiones remotas. En otro dispositivo la ubicación se abre por texto. |
| Referencia al evento del sistema (id/calendario al importar) | **No (local)** | Solo deduplicación de la importación en este dispositivo. |
| Alarmas y avisos programados | **No** | Cada dispositivo programa los suyos según el modo de notificación compartido. |
| Preferencias (tema, idioma, orden de categorías, recientes/favoritas) | **No** | Configuración personal del dispositivo. |

Garantías verificadas en el código:

- Una actualización remota **no pisa** una nota con cambios locales
  pendientes (la aplicación remota comprueba la cola `sync_outbox`
  antes de aplicar, y la descarga omite claves con cambios pendientes).
- Los cambios locales se guardan en `sync_outbox` (SQLite) y sobreviven
  al reinicio; solo se retiran de la cola cuando el servidor confirma
  la escritura. Ante un conflicto de revisión, la app no sobreescribe:
  pide resolución (quedarse con la copia local o la compartida).
- Las eliminaciones se propagan con tombstones (`delete` en la cola +
  RPC de borrado lógico) en turnos y notas.
- Al aplicar una nota remota se conservan los campos locales listados
  arriba (`isCompleted`, `recurrence`, `categorias`, `latitude`,
  `longitude` y la referencia al sistema), por lo que sincronizar nunca
  los borra.

## Migración futura propuesta (NO aplicada, requiere autorización)

Si se decide compartir también completada/recurrencia/categorías/
coordenadas, haría falta: columnas nuevas en `shared_calendar_notes`
(`is_completed boolean`, `recurrence text`, `categorias text[]/jsonb`,
`latitude double`, `longitude double`), actualizar los RPC
`save_shared_calendar_note` y los parámetros enviados por la app, y
aplicarla primero en un proyecto de pruebas validando la app contra él
antes de tocar producción.
