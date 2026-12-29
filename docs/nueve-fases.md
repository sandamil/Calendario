# Validación de Calendario

Usar instalaciones de pruebas y datos sintéticos. Ninguna de estas comprobaciones requiere borrar el almacenamiento de una instalación habitual.

1. En Android ocultar el calendario compartido anterior, dejar uno personal y comprobar los indicadores de mes, hoy y próximas notas en los widgets. Repetir sin red y al cambiar de cuenta. Ocultar un calendario no silencia avisos.
2. Verificar los avisos después de reiniciar y de cambiar la hora, con permisos concedidos y denegados. Los avisos de turno usan identificadores negativos. Una excepción al programar evita la limpieza final de turnos. Las notas reutilizan sus avisos secundarios antes de retirar sobrantes. Comprobar fallos parciales y ausencia de duplicados en el teléfono.
3. Intentar eliminar una nota cambiada desde otra pantalla. Debe conservarse la edición más reciente. Repetir con ocurrencias de una serie.
4. Usar cuentas de prueba para titular, familia y trabajo. Conceder y retirar acceso por grupo e individual, comprobar revocación del último vínculo y reconexión. Los tests del cliente no comprueban las políticas del servidor. Validar restauración en otro perfil y comparar títulos, fechas, series y avisos.
5. En iPhone, comprobar apertura en modo avión, una actualización con dos ventanas y una edición pendiente. Repetir con una ventana, aplazar y aceptar. Probar una cuota reducida en perfil de laboratorio.
6. Antes de publicar, Pages ejecuta el analizador, las pruebas Flutter y Chrome, la compilación y los simuladores de navegador y worker. La prueba de integración SQLite para un dispositivo de laboratorio está en integration_test/calendar_local_test.dart y usa rutas temporales independientes.
7. Ejecutar `dart tool/benchmark_series.dart` para comprobar 30 meses de 80 series diarias desde 2001. Mide únicamente la expansión de fechas en la VM. Medir aparte inicio, memoria, batería, lector de pantalla y legibilidad al 200 % en dispositivos reales.
8. Probar edición de una fecha, cambios de turno y acciones de papelera. Las personalizaciones están ligadas a la identidad de la serie y el instante de la ocurrencia. Cambiar la hora de la serie puede dejar de mostrarlas. Antes de vaciar la papelera, revisar la cuenta y la selección.
9. Verificar Web Push en un entorno de prueba antes de activarlo. El cliente admite novedades generales, sin recordatorios privados. Los avisos ICS siguen disponibles.

## Servicio opcional de novedades

El servidor no se instala en Pages. El envío se mantiene desactivado sin configuración. En tool/push, usar Node 24, `npm ci --ignore-scripts` y `node test.mjs` para probar alta y baja con datos desechables, sin entregar mensajes reales.

Para un despliegue posterior, generar las claves con la herramienta de web-push y guardar la privada en el gestor de secretos del servidor. No guardar claves privadas, suscripciones ni bases de datos en Git o en la web. Configurar en el servidor las variables siguientes.

- PUSH_DB apunta a una ruta SQLite absoluta, privada y persistente fuera de la raíz web.
- PUSH_ORIGIN identifica el origen HTTPS sin ruta ni barra final. En Pages corresponde a https://sandamil.github.io.
- VAPID_CONTACT contiene el contacto del operador con prefijo mailto. VAPID_PRIVATE y VAPID_PUBLIC contienen la pareja VAPID.
- Ejecutar `node service.mjs serve` tras un proxy HTTPS que limite peticiones y tamaño. Solo escucha en 127.0.0.1, puerto 8787 por defecto. Exponer únicamente /devices. No registrar cuerpos de peticiones. El alta es pública para suscripciones de navegador, sin vincular cuentas. Revisar límites de uso y política de privacidad antes de habilitarla.
- Configurar las variables públicas de Actions PUSH_ENDPOINT con la URL HTTPS completa de /devices y VAPID_PUBLIC con la clave pública. La siguiente compilación mostrará el control en Ajustes.
- Para una prueba autorizada, usar un servidor aislado con un único dispositivo suscrito. Cerrar la PWA y ejecutar desde el servidor `node service.mjs send prueba-01`. El comando envía a todos los dispositivos de esa base. Repetir el último ID evita un segundo envío tras éxito. Probar la apertura y la baja en Ajustes.
- La suscripción contiene el destino y las claves de entrega del navegador. La baja en línea elimina el registro. Si falla la red, el cliente intenta anular la suscripción del navegador igualmente. Las respuestas 404 y 410 del proveedor eliminan registros caducados. Acordar la retención de registros pendientes antes del despliegue.
