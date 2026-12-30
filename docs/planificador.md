# Planificador

Abre Menú → Planificador. En pantallas anchas hay navegación lateral. Se puede acceder a la búsqueda con Ctrl o Cmd + F y volver a Hoy con Alt + H.

## Qué se guarda

- Hoy y Buscar consultan la agenda del año seleccionado y respetan la visibilidad de los calendarios. Si falta conexión, los resultados compartidos pueden ser incompletos. No interpretes un hueco como disponibilidad confirmada.
- Jornada estima horas según el cuadrante. No registra fichajes. Comparar propone huecos para los próximos 31 días. Año permite recorrer los meses.
- Los permisos, series, archivos y calendarios ICS permanecen en el dispositivo hasta que se activa la sincronización del Planificador por cuenta. No aparecen automáticamente en la agenda principal. Guarda los originales antes de borrar los datos del navegador. Las direcciones ICS pueden contener credenciales. Usa solo enlaces de confianza accesibles mediante HTTPS que permitan la lectura desde el navegador.
- La sincronización opcional al volver usa el grupo vinculado. Los conflictos requieren revisión. Los cambios directos sobre calendarios compartidos necesitan conexión.
- Las copias cifradas protegen la copia general de notas y turnos. Excluyen los datos propios del Planificador. Para recuperar datos, descifra y exporta la agenda completa y usa la restauración habitual. Exportar solo notas o turnos no sustituye automáticamente registros. Los archivos descifrados contienen información privada.
- En la PWA, prueba primero con una fila como `01/04/2027 M 08:00 16:00`. El reconocimiento de PDF e imágenes se ejecuta en el navegador. Comprueba los resultados antes de importar.

## Preparación y validación

Con Node 24, después de compilar Flutter web, ejecuta en orden

```sh
npm ci --prefix tool/reader --ignore-scripts --no-audit --no-fund
node tool/reader/prepare.mjs
python3 tool/prepare_pwa.py
node tool/test_pwa_worker.mjs
node tool/test_pwa_client.mjs
npm ci --prefix tool/push --ignore-scripts
node tool/push/test.mjs
```

El lector descarga recursos del propio sitio bajo demanda. La primera lectura requiere conexión.

## Servicios del Planificador

En Conexión y copias activa la sincronización en cada dispositivo con la misma cuenta. Se sincroniza el documento completo (hasta 10 MB), incluidos adjuntos y URL de suscripciones. La revisión evita sobrescribir cambios concurrentes. Si hay conflicto, exporta ambas versiones antes de elegir. Este JSON sirve para consulta y no se importa mediante la restauración de la agenda. Desactivar conserva la copia remota. La opción PLANNER_CLOUD=false deshabilita en la compilación los controles de almacenamiento remoto e intercambios.

La copia diaria cifrada de la agenda requiere una sesión abierta con la contraseña desbloqueada. Se permiten 30 copias y 32 MB por cuenta. Al agotar la cuota, guarda y retira versiones antiguas manualmente. El historial no se borra automáticamente.

Los intercambios compartidos requieren permiso de edición para ambas personas. Una revisión desactualizada impide que se modifiquen los turnos.

## Avisos web

Para probar en iOS instala la PWA en la pantalla de inicio, abre la sesión y activa los avisos en Ajustes. En Planificador → Avisos programa la semana. Comprueba con una cita a 20 minutos durante el día y con la PWA cerrada. Cancela los recordatorios o desactiva la suscripción antes de cerrar sesión. Una suscripción corresponde a una cuenta.

El dispositivo calcula hasta 64 horarios para siete días del año visible y los renueva al entrar, volver y durante el uso del Planificador. Se agrupan horas repetidas. Los recordatorios de agenda son genéricos y se omiten entre las 22 y las 8. El aviso diario invita a revisar la agenda. Tras editar, vuelve a abrir el Planificador para actualizar horarios. Los cambios de turnos, notas compartidas, permisos e intercambios generan avisos independientes. Una invitación por código sin cuenta vinculada no tiene un destinatario de avisos.

El servicio de producción usa tool/push/dispatch.mjs con web-push y un temporizador systemd cada minuto. El proceso solo necesita conexiones salientes. La variable TOKEN coincide con un resumen SHA-256 en private.push_config. PUBLIC y PRIVATE forman las claves VAPID. Mantén las credenciales fuera del repositorio. La comprobación sin envío se ejecuta con node dispatch.mjs --check. Cada hora se verifica la versión de offline.js. El servicio SQLite antiguo es independiente y no interviene en esta ruta.

Para detener la entrega desactiva calendario.timer en el contenedor dedicado. Para volver a la versión previa de la PWA publica el árbol de la etiqueta backup/antes-servicios-5c0e951. Conserva las tablas nuevas para no perder registros.
