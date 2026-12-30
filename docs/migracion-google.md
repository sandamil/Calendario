# Migración desde Google Calendar

## Importar sin iniciar sesión

Abre Ajustes → Migrar desde Google Calendar, o Notas → ⋮ → Importar .ics, ZIP o Google. Guarda una copia JSON en un lugar privado antes de empezar. Esa copia no está cifrada y cubre las notas y cuadrantes locales, sin el historial del asistente ni los calendarios en línea.

1. Acota el periodo. De forma inicial incluye el año anterior, el actual y el siguiente.
2. Elige un archivo ICS o el ZIP exportado por Google. Se procesan los ICS sin extraer archivos a disco. Los límites son 20 MB de entrada, 200 entradas ZIP, 32 MB de calendarios descomprimidos y 15.000 citas. Divide las exportaciones mayores.
3. Selecciona un calendario de origen cada vez. Las series se expanden dentro del periodo. Las citas importadas son independientes. Comprueba las excepciones, las horas de verano y el horario de las citas de día completo.
4. Escoge notas, turnos o un calendario en línea con permiso de edición. Puedes crear un calendario privado en tu cuenta. Para convertir eventos en turnos, elige el título original y la plantilla. Esta determina el color y el horario. Repite el proceso con cada equivalencia.
5. Pulsa Analizar sin guardar. Revisa las incidencias, desmarca las citas que no quieras e incluye individualmente las actualizaciones. El filtro de búsqueda conserva las selecciones ocultas. Un mismo título y hora puede corresponder a citas distintas. El asistente omite posibles duplicados por precaución.
6. Confirma la selección. Los eventos locales siguen las reglas de sincronización de la aplicación. En notas se conserva el primer aviso relativo compatible. En la PWA renueva los avisos desde el Planificador. Los colores de Google se conservan como texto cuando están disponibles.
7. Comprueba el resultado repitiendo el análisis con el mismo origen, destino y periodo.

## Deshacer

El historial reside en el dispositivo donde se importó el lote. Las escrituras locales se agrupan en una transacción con un registro de las versiones anteriores. Un fallo revierte el lote local. Una edición posterior bloquea su reversión para evitar perderla. No borres los datos del navegador si necesitas el historial.

En calendarios en línea solo se insertan notas nuevas. Las operaciones se confirman por separado y pueden interrumpirse. Si falla la red, revisa el destino y el historial antes de repetir. La reversión en línea retira los eventos para todos los participantes y se detiene ante un cambio de revisión. Una respuesta perdida puede dejar una cita sin registrar en el historial. No se eliminan calendarios ni eventos de Google.

## Conexión directa y revisión de cambios

Con Preparar acceso a Google y Conectar con Google se solicita acceso de lectura. El asistente usa un token en memoria y consulta las páginas del periodo seleccionado. Cerrar la conexión descarta el cliente local. La autorización se gestiona desde la cuenta de Google.

Para comparar vuelve a leer el mismo calendario y elige el mismo destino. Las modificaciones de Google se pueden seleccionar si la cita local no se ha modificado. Para una edición local compatible, pulsa la nube y comprueba el resumen antes de conceder escritura. Se envían título, lugar y horario de una cita con hora previamente vinculada por API. Una revisión remota distinta bloquea el envío mediante If-Match. El historial local no revierte ese envío. Las ediciones simultáneas requieren revisión manual. No hay sincronización en segundo plano, propagación de borrados ni publicación automática de nuevas notas.

## Verificación antes de habilitar para usuarios

El cliente web público se toma de la configuración existente del proyecto y admite GOOGLE_CALENDAR_CLIENT mediante dart-define. No almacenes secretos OAuth en Flutter. Verifica en Google Cloud la API Calendar, la pantalla de consentimiento y el origen JavaScript https://sandamil.github.io. Para Android verifica el paquete ajat.calendario.turnos y los certificados de las firmas de prueba y de distribución. Prueba en una cuenta de ensayo con un calendario sin invitados antes de usar datos personales.

- [Lectura de eventos por periodo](https://developers.google.com/workspace/calendar/api/v3/reference/events/list)
- [Edición parcial de eventos](https://developers.google.com/workspace/calendar/api/v3/reference/events/patch)
- [Control de versiones de Google Calendar](https://developers.google.com/workspace/calendar/api/guides/version-resources)
