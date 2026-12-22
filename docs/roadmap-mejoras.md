# Roadmap de mejoras — estado y siguientes fases

> Actualizado el 2026-12-22. Coste de lo ya incorporado: 0 € (servicios gratuitos/sin clave).

## Hecho

| Pieza | Estado |
|---|---|
| Festivos España nacionales + autonómicos | ✅ API gratuita Nager.Date (sin clave), caché por año, comunidad seleccionable en Ajustes → Festivos y eventos |
| Festivos locales | ✅ Como eventos anuales propios (CRUD en la misma pantalla) |
| Cumpleaños, santos y aniversarios | ✅ Como eventos anuales propios con tipo y emoji; se ven en el calendario (punto) y el widget |
| Tareas completadas | ✅ Toggle en lista/agenda, pendientes primero, widget excluye completadas, BD v6 compatible con backups antiguos |
| Notas con fechas límite y recordatorios | ✅ Ya existía (inicio/fin, recordatorio notificación/alarma) |
| Importar/exportar .ics | ✅ Desde Notas → menú ⋮ (exportar todas / importar fichero) |
| Turnos recurrentes (cuadrantes) | ✅ Ya existía (secuencias cíclicas día a día, máx. 366) |
| Sincronización entre dispositivos | ✅ Supabase: turnos del cuadrante + notas en tiempo real (ver docs de sync) |
| Widgets calendario/notas | ✅ v1 redimensionables 2×2–4×4 aprox. |

## Pendiente y viable (sin servicios de pago)

### Calendario del sistema (vía para Google Calendar sin verificación OAuth)
- Plugin `device_calendar` (Android CalendarContract / iOS EventKit): la cuenta
  de Google del teléfono ya aparece ahí, así que leer/escribir eventos del
  sistema cubre “vincular Google” e “incorporar eventos de otras apps” sin
  pasar la verificación de scopes sensibles de Google (CASA, con coste/effort).
- Fase siguiente: toggle en Ajustes para exportar notas/turnos al calendario
  del sistema e importar eventos del sistema como notas (sin duplicados por
  título+fecha en una primera versión).

### GVA +Salut y otras apps de salud
- Sin API pública documentada: la vía práctica es la exportación **.ics**
  desde la app de salud (si la ofrece al compartir la cita) e **importarla**
  desde Notas → Importar .ics (ya disponible).

### Meteorología (gratuita)
- **Open-Meteo**: sin clave, uso gratuito razonable, atribución requerida.
  Geocodificación de ciudades + forecast diario/horario (código de tiempo,
  temp. máx/mín).
- Plan: ubicación manual/buscable en Ajustes, caché diaria, icono+temp en la
  vista Agenda y en el widget de calendario (vía caché compartida que ya usa
  el widget para festivos). Sin claves ni coste.

### Notas recurrentes (RRULE)
- Hoy las notas son puntuales; los cumpleaños/santos anuales ya cubren el
  caso anual como eventos de calendario. Fase RRULE completa (diaria/
  semanal/mensual) requeriría expandir ocurrencias en consultas de agenda,
  marcadores y widget — hacerlo solo si se usa de verdad.

## No recomendado / con coste oculto

- **Google Calendar API directa (OAuth)**: los scopes de calendario son
  “sensibles/restringidos” en Google: verificación de la app y evaluación
  CASA para producción, coste y mantenimiento. La vía de calendario del
  sistema logra lo mismo en el teléfono sin ese coste.
- **APIs de festivos/meteo de pago**: innecesarias; Nager.Date y Open-Meteo
  cubren el caso español y el tiempo con nivel gratuito.

## Orden sugerido

1. Calendario del sistema (lectura/escritura opcional).
2. Tiempo (Open-Meteo) en Agenda + widget.
3. RRULE en notas solo si hay uso real.
4. Mediación de anuncios (más relleno tras rechazo de consentimiento).
