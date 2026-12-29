# Planificador

Abre Menú → Planificador. En pantallas anchas hay navegación lateral. Se puede acceder a la búsqueda con Ctrl o Cmd + F y volver a Hoy con Alt + H.

## Qué se guarda

- Hoy y Buscar consultan la agenda del año seleccionado y respetan la visibilidad de los calendarios. Si falta conexión, los resultados compartidos pueden ser incompletos. No interpretes un hueco como disponibilidad confirmada.
- Jornada estima horas según el cuadrante. No registra fichajes. Comparar propone huecos para los próximos 31 días. Año permite recorrer los meses.
- Los permisos, series, archivos y calendarios ICS son locales al Planificador y están separados por cuenta. No aparecen automáticamente en la agenda principal. Guarda los originales antes de borrar los datos del navegador. Las direcciones ICS pueden contener credenciales. Usa solo enlaces de confianza accesibles mediante HTTPS que permitan la lectura desde el navegador.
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

## Funciones opcionales de servidor

La compilación predeterminada mantiene desactivados el historial de copias en nube y las solicitudes de intercambio entre cuentas. Antes de habilitar PLANNER_CLOUD mediante dart-define, revisar y probar la migración 20261229131000_planner.sql en un entorno de ensayo con las migraciones anteriores. Verificar permisos y revisiones con dos miembros y una tercera cuenta sin acceso. Definir cuotas y retención antes de producción. La copia diaria solo se comprueba mientras el Planificador tiene la clave en memoria y al regresar. El historial muestra las últimas 30 versiones.

Para avisos personales hacen falta PUSH_ENDPOINT, VAPID_PUBLIC, suscripción activa, servicio actualizado y un proceso único que ejecute `node tool/push/service.mjs due` cada minuto con el mismo entorno privado que serve. No guardar secretos en la PWA. La programación reemplaza la lista del dispositivo, incluso si se comparte entre cuentas. Cancelarla antes de cerrar sesión. Solo se envían horarios junto con la suscripción. Los horarios también son datos privados. Se omiten recordatorios nocturnos, se agrupan horas idénticas y se descartan envíos pendientes con más de 15 minutos de retraso. Reprogramar después de modificar la agenda o al cambiar de semana.
