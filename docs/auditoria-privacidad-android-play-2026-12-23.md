# Auditoria de privacidad Android / Google Play
Fecha: 2026-12-23
Rama revisada: main, checkout temporal de Forgejo.
Alcance: Android y distribucion Google Play. No se modificaron servicios ni consolas de produccion.

## Hallazgos verificados en codigo

### Cuenta y sincronizacion
- lib/main.dart inicializa Supabase y llama a SupabaseSyncService.instance.startIfLinked().
- La sincronizacion compartida usa Supabase Auth y la tabla shared_calendar_notes (Postgres/Realtime).
- El payload compartido contiene datos de la nota/cuadrante compartido, incluidos titulo, contenido, ubicacion textual, fechas y opciones de importancia/notificacion.
- El codigo local conserva en el dispositivo alarmas, categorias, recurrencia, completado y coordenadas; esos campos no forman parte del payload remoto observado.
- La sincronizacion remota respeta cambios locales pendientes y conserva los campos exclusivamente locales al aplicar una revision remota.
- No se encontro una implementacion de borrado de cuenta en los servicios de sincronizacion revisados. La politica in-app afirma que la cuenta se puede eliminar desde la pantalla de sincronizacion; esa afirmacion no esta respaldada por el codigo revisado.

### Firebase y mensajeria
- Firebase Core y Firebase Messaging estan en las dependencias Android.
- CloudMessagingUtils.getInstallationId() se invoca desde dev_page.dart, una pantalla de desarrollo.
- No se encontro una llamada a CloudMessagingUtils.init() en el codigo de aplicacion revisado. Por tanto, no afirmar que las notificaciones push FCM esten habilitadas para el flujo normal sin verificar el arranque y el backend.
- Debe revisarse si el identificador de instalacion obtenido desde la pantalla de desarrollo se transmite o almacena en algun servicio.

### Publicidad y consentimiento
- CalendarioAds.prepare() se inicia en main.dart para plataformas moviles no web.
- ads_service.dart inicializa Google Mobile Ads y utiliza UMP para actualizar informacion de consentimiento, mostrar el formulario requerido y consultar si se pueden solicitar anuncios.
- El codigo tambien ofrece el formulario de opciones de privacidad UMP.
- Esto acredita integracion en el cliente, pero no demuestra por si solo que la configuracion de cada unidad publicitaria, los SDK de terceros, el mensaje de consentimiento y la declaracion de Google Play sean correctos en produccion.

### Calendario del sistema
- Android utiliza un MethodChannel para leer calendarios y eventos del dispositivo.
- La importacion requiere permisos del calendario Android y crea notas locales.
- La identidad del evento importado se ha preparado como metadato local (calendario, ID del evento y comienzo de la ocurrencia); no se ha incorporado al payload compartido de Supabase.

## Discrepancias de la politica in-app actual
- Nombra Firebase Authentication y Cloud Firestore como proveedores de cuenta/sincronizacion, pero el flujo revisado usa Supabase Auth/Postgres/Realtime.
- Afirma que las notas no se sincronizan, pero existe sincronizacion de notas compartidas.
- Afirma que el usuario puede borrar su cuenta desde la pantalla de sincronizacion; no se encontro esa funcion en los servicios revisados.
- Deja pendiente la identidad legal y el domicilio del responsable.
- Las descripciones de acceso al grupo, conservacion, seguridad y eliminacion no se deben dar por verificadas hasta contrastarlas con politicas RLS, backend y configuracion real del proyecto.

## Datos que siguen sin verificar (no completar por suposicion)
- Region de alojamiento de Supabase, subencargados, transferencias internacionales y acuerdos aplicables.
- Politicas RLS efectivas de todas las tablas y canales Realtime.
- Retencion y borrado efectivo de cuentas, perfiles, grupos, invitaciones, notas y copias de seguridad.
- Datos concretos recogidos por Google Mobile Ads en cada plataforma y configuracion de anuncios personalizados/no personalizados.
- Uso real de Firebase Cloud Messaging en produccion y ciclo de vida de sus tokens.
- Cifrado en transito y en reposo segun configuracion efectiva de cada proveedor.
- Bases juridicas y plazos de conservacion, que requieren decision del responsable y revision legal.
- Declaracion actual de Data safety de Play Console y correspondencia con los SDK/servicios de la version publicada.

## Acciones recomendadas antes de declarar cerrada la auditoria
1. Contrastar la configuracion real de Supabase: region, Auth, RLS, Realtime, funciones, borrado y retencion.
2. Confirmar si FCM se usa en produccion; si no se usa, retirar o aislar la ruta de desarrollo y documentar la decision.
3. Revisar la configuracion UMP, los mensajes por region, las unidades de anuncios y el comportamiento en una instalacion limpia del EEE.
4. Corregir la politica de privacidad y la ficha Data safety solo despues de cerrar los puntos anteriores. No afirmar borrado de cuenta hasta implementar y probar un flujo real o documentar una via externa efectiva de solicitud.
5. Completar domicilio del responsable y validar identidad, contacto, bases juridicas, retencion y derechos con asesoramiento apropiado.
6. Verificar la declaracion de Google Play contra la build Android realmente distribuida.

## Cambios de este trabajo
- No se modifico Supabase de produccion, Firebase, AdMob, UMP ni Play Console.
- No se aplico ninguna migracion remota.
- Los metadatos de identidad de evento se mantienen locales; no se necesita una migracion Supabase para esos campos mientras no se decida sincronizarlos.
- La auditoria queda abierta hasta verificar los puntos anteriores.
