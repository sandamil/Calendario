# Calendario · Cambios de Android en desarrollo

La rama mejoras/android-calendario parte de d4fcc82. Se mantiene la versión 3.1.0+58. Android usa orientación vertical, respeta la escala del sistema y deja espacio para gestos. No hay un diseño horizontal nuevo.

## Funcionamiento

- Al restaurar un JSON se muestra un resumen de altas, cambios y bajas locales. La siguiente restauración permite recuperar el estado anterior desde el mismo dispositivo. Esta copia interna no sustituye a una copia externa. Las operaciones de restauración no generan cambios nuevos en las colas de sincronización.
- Se conserva la hora civil al crear una nota. No se modifican las horas de notas históricas. El permiso de avisos se solicita al usar la función. En el detalle se distingue entre programado, aproximado, pendiente y vencido.
- Las series usan la repetición de Android cuando la próxima fecha coincide con la regla nativa. Si la serie empieza más adelante o necesita ajustar el último día de mes, se preparan hasta 16 avisos y se renuevan al volver a la app. Sin volver a abrirla, esas series pueden agotar los avisos.
- Los widgets se actualizan tras cambios locales, sincronización y restauración. Se puede pulsar una fecha o una nota. Los avisos abren el detalle de la nota o seleccionan el día del turno.
- En sincronización se eligen las notas que se envían por cuenta y grupo. La selección inicial queda vacía, también para grupos existentes. Las notas nuevas necesitan selección. Desmarcar no borra lo enviado anteriormente. Se siguen recibiendo los datos compartidos del grupo. Las descargas usan páginas de hasta 250 registros y un límite temporal del servidor.
- La importación del calendario del teléfono pide lectura. Al exportar se elige un destino con escritura y se solicita el permiso correspondiente. Se comprueban duplicados dentro del destino por título e instante.
- La vista previa ICS indica las fechas y advierte sobre reglas complejas. Se admiten frecuencias diarias, semanales, mensuales y anuales simples. Se convierte la primera fecha con TZID conocido. Las repeticiones posteriores siguen la hora local del dispositivo.

## Validación antes de distribuir

1. Ejecutar flutter analyze y flutter test. Comprobar la creación de notas en invierno y verano y la edición con permiso denegado. Concederlo y volver. Confirmar una sola entrega con la pantalla bloqueada, también después de reiniciar y con ahorro de batería.
2. En un teléfono físico colocar widgets de día, semana, mes y notas. Editar y borrar registros, pulsar celdas y abrir notificaciones con la aplicación cerrada y abierta.
3. Con dos cuentas de prueba y un grupo desechable elegir solo una de dos notas, confirmar el alcance de la subida, cambiar de cuenta y comprobar más de 250 registros. Restaurar una copia anterior y comprobar el segundo teléfono. Verificar conflictos y recuperación sin conexión.
4. Probar importación y exportación con dos cuentas de calendario, una de solo lectura y dos exportaciones consecutivas. Revisar una serie con excepciones antes de confirmar.
5. Verificar Android 16, pantalla pequeña, gestos y tres botones, escalas del 100, 150 y 200 %. Repetir las pruebas de componentes Flutter compartidos antes de cualquier despliegue web.
