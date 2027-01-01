# TableCalendar en Android y PWA

Se mantiene TableCalendar 3.3.0. No hay migraciones de datos ni cambios de esquema.

## Uso

- Desliza horizontalmente para cambiar de página. Para desactivar el gesto vertical, mantén pulsado un día y cambia el interruptor. Esta elección se guarda en el dispositivo.
- Añadir turno y Añadir nota abren los formularios habituales con selector de calendario.
- Para pintar, elige un tipo local y toca o arrastra por los días de destino. Comienza sobre un día marcado para desmarcar. Puedes cambiar de mes sin perder la selección. Revisa las fechas antes de guardar. La X descarta la selección.
- Pintar permite elegir entre «Turnos sueltos» y los cuadrantes locales visibles con turnos. Copiar conserva el cuadrante local. Cada copia tiene su propia identidad. Los solapamientos requieren revisión.
- Para mover una nota local simple, elige Mover y toca o arrastra hasta el destino. Se conserva la hora de inicio local, la duración y la antelación del aviso. Si la hora no existe por el cambio horario, elige otra fecha. Las series, las notas del sistema y los eventos remotos quedan fuera de esta edición rápida.
- Deshacer está disponible ocho segundos. Si se ha modificado una copia del lote, la operación de deshacer se cancela entera.

## Funcionamiento y pruebas

Las fechas de la cuadrícula son días civiles entre enero de 2000 y diciembre de 2050. Las notas se agrupan por la hora local del instante guardado. Las series se expanden en una ventana de tres meses. Cambiar solo el día conserva los índices.

En calendarios compartidos, avanzar un mes reutiliza los dos meses solapados y pide el mes nuevo. Se reduce el intervalo leído, aunque siguen existiendo consultas separadas para turnos y notas. La caché vive en memoria. Al refrescar permisos o cambiar de cuenta se reconstruye. Los cambios de otros dispositivos pueden tardar hasta el próximo refresco correcto.

Para repetir las comprobaciones, ejecutar por separado desde la raíz del proyecto.

```sh
flutter analyze --no-pub
TZ=Europe/Madrid flutter test --no-pub
flutter test --no-pub --platform chrome test/home/calendar_engine_test.dart
```

El ensayo de 10 000 notas cronometra la construcción del índice y 12 ventanas con 30 consultas y comprobaciones por ventana. No mide la fluidez de la interfaz.

## Validación física pendiente

En Android y en la PWA instalada en iPhone, usar datos de prueba. Comparar apertura, 30 selecciones y 12 cambios de mes con y sin calendarios compartidos. Registrar memoria, fotogramas lentos, tiempo hasta mostrar contenido y volumen de red. Verificar meses de cuatro, cinco y seis filas, gesto de volver de iOS, semanas de cambio horario, texto grande, modo oscuro y desconexión. Confirmar avisos tras mover y deshacer. Comprobar la retirada de acceso con dos cuentas de prueba tras refrescar permisos.
