# Agenda · Android y PWA

Se mantiene la versión de Android. No se modifican las notas históricas, los esquemas ni los permisos del servidor. Una fecha civil representa el día elegido en el dispositivo. Para comprobar medianoche se guardan y leen cuatro notas a las 00:00 en SQLite temporal con la zona de Madrid. Un cambio posterior de zona horaria puede alterar el día local de un instante.

## Alcance por prioridad

1. Pintar interpola posiciones omitidas durante el arrastre. Hay hasta 30 pasos de selección, deshacer y rehacer. El subrayado muestra turnos locales visibles al abrir el editor. No borra turnos guardados.
2. Planificador muestra los recuentos de las dos colas locales. No equivalen a envíos pendientes de una cuenta concreta. La actualización comprueba la cuenta y los conflictos se pueden aplazar.
3. Android agrupa solicitudes próximas de revisión de alarmas y ofrece revisión manual. Las series especiales mantienen el límite de 16 avisos y requieren volver a abrir la app.
4. La PWA bloquea la actualización manual durante el alta del calendario, la selección de turnos y el asistente de importación. No conserva borradores al forzar el cierre.
5. La revisión manual solicita también actualizar los widgets. El recuento refleja las solicitudes de alarma del sistema, no la entrega.
6. Los recuentos usan SQL agregado, el buscador evita normalizar texto sin consulta y los resultados se amplían en grupos de 80.
7. Al pintar se puede elegir un cuadrante local visible. Copiar conserva el origen. El editor permite hasta 180 fechas por lote.
8. Mis calendarios indica el nivel efectivo y explica qué implica ocultar un calendario. No cambia permisos.
9. El asistente de Google muestra cuántas citas seleccionadas están fuera del filtro y permite desmarcarlas sin importar.
10. El Planificador valida el formato y comprueba que la copia cifrada se descifra antes de exportarla. El recordatorio a los siete días es local y no garantiza que el archivo siga disponible.
11. El resumen laboral cuenta horas civiles de 22 a 6 y turnos que empiezan en festivo visible o fin de semana. Compara con el objetivo anual, sin calcular nóminas.
12. Repetir aplica el patrón seleccionado a 2, 4 u 8 semanas incluyendo la primera. Repetir otra vez usa la selección ampliada. Las fechas posteriores a diciembre de 2050 se excluyen.
13. La búsqueda combina calendario, texto, turno, recordatorio, fin de semana, pendiente y nocturnidad en el año seleccionado.
14. Mantener pulsado un día ofrece más contraste para los meses contiguos. El ajuste es local.
15. Avisos del Planificador resume y agrupa por día los eventos próximos del año consultado. El registro es local.

## Verificación restante

En Android físico comprobar reinicio, permisos, ahorro de batería, avisos y tamaños de widget. En iPhone probar con la PWA instalada, dos ventanas y modo avión. Comparar arrastres rápidos, texto grande y memoria en ambos. En dos cuentas de prueba provocar un conflicto, aplazarlo y revocar permisos. Verificar una copia externa en un perfil aislado.

Quedan para desarrollo adicional la renovación autónoma en segundo plano, ajustes por widget, borradores persistentes, edición masiva remota y borrado en bloque, sincronización continua con Google, restauración selectiva, plantillas persistentes y actividad compartida del servidor.
