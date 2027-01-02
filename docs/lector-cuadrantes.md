# Reconocer cuadrantes

El escáner está en Cuadrantes, Crear cuadrante y Planificador → Importar cuadrante. La lectura no crea turnos hasta confirmar la importación. Crear un tipo de turno y guardar una plantilla son acciones independientes.

## Prueba de principio a fin

1. Abre el [PDF](cuadrante-ejemplo.pdf) o el [CSV](cuadrante-ejemplo.csv) con dos trabajadores ficticios. Elige Ana y confirma el 1 de abril de 2027. La primera columna de datos debe corresponder al primer día de la fila.
2. Revisa las 30 celdas. La secuencia esperada es M M T T N N L L L L, repetida tres veces. Para Alex empieza en T. Cambia el código de un día para comprobar cómo se marca una excepción.
   - Usa **Comparar con la foto** para ampliar el original. Si falta un día, toca su fecha e inserta un hueco. Si sobra un código, elimínalo desde la primera fecha afectada. Comprueba el último día y usa **Deshacer corrección** si hace falta.
   - Abre **Revisar posibles errores** para comparar con la rotación. Acepta cada cambio solo si coincide con el original. Resuelve los huecos antes de guardar una plantilla.
3. Revisa horarios y abreviaturas. Puedes asociar un código a un turno existente, crear un tipo o excluir esos días sin desplazar los demás. Comprueba especialmente los descansos. Un signo de interrogación indica una celda dudosa o vacía. Corrígela tocando el día o exclúyela.
4. Si guardas una plantilla, se conservan en este dispositivo el nombre elegido, el patrón sin excepciones cuando se detecta, las equivalencias y el índice de fila sugerido. Al reutilizarla vuelve a confirmar la persona y la fecha. Una empresa puede reordenar las filas.
5. Para proyectar el ciclo usa Generar hasta. En la vista previa aparecen en azul las proyecciones y en naranja las posibles excepciones o dudas. Para corregir la proyección cambia el origen y genera de nuevo.
6. Selecciona un destino mediante el nombre de un cuadrante local. Para probar usa un nombre nuevo. Los días tachados ya tienen turno en el destino. Revisa el resumen y los solapamientos, cancela o confirma.
7. Deshacer importación se mantiene disponible hasta cerrar el asistente. Utiliza los identificadores y las claves de sincronización de las altas y comprueba su contenido antes de eliminar el lote. Una edición o revisión sincronizada puede impedir la reversión. No afecta a los turnos que ya existían.

## Fotos y documentos

- Elige cámara o archivo. Al fotografiar, incluye los días consecutivos y el nombre, usa buena iluminación y ajusta las cuatro esquinas. Es posible girar y realzar el contraste. En la PWA el navegador decide si abre la cámara o el selector.
- Se procesan los archivos en el dispositivo. En Android se usa ML Kit con el modelo latino integrado y PdfRenderer. En la PWA se descargan PDF.js y Tesseract con el modelo español desde la propia aplicación. La primera lectura puede requerir conexión. No se envían las fotos al servidor para reconocerlas. Los turnos confirmados sí pueden sincronizarse según la configuración del destino.
- JPG, PNG, PDF de hasta ocho páginas, primera hoja XLSX, CSV sencillo y TXT. Hasta 12 MB por archivo y 20 megapíxeles por imagen. Se selecciona una página y una fila por operación. Para texto ambiguo conviene pegar solo los códigos, separados por espacios y con ? en los huecos.
- Se estima una rotación de hasta 62 días con al menos dos observaciones mayoritarias por posición, al menos un 75 % de días conocidos y como máximo un 15 % de excepciones entre los conocidos. En ciclos de cuatro o más días se admite una observación única en una posición con hueco si hay al menos dos ciclos menos un día de datos conocidos. Se favorecen los ciclos cortos. El porcentaje de coincidencia compara la rotación con los códigos leídos. No garantiza que la foto esté bien reconocida ni que la empresa mantenga el ciclo.
- La ventana máxima es de 366 días desde el inicio. En cuadrantes existentes, los huecos y días con varios turnos quedan como dudosos. El lector está pensado para una fila por persona y un código por día. No interpreta turnos solo por color, varios bloques en la misma celda, hojas con celdas combinadas complejas ni permisos de escritura en calendarios remotos.

## Validación

Las pruebas de motor, pantalla y SQLite cubren ciclos, huecos, excepciones, XLSX, perspectiva, confirmación, cancelación, plantillas, reversión y conflicto dentro de la transacción. En Chrome se probaron además el PDF de ejemplo y una tabla sintética con cuadrícula de 30 días y dos filas. Los 60 códigos coincidieron en PNG y en JPEG, incluidos los dos ciclos de diez días. Esta muestra no estima la precisión de fotografías reales.

Pendiente de validación física en Android y en la PWA instalada en iPhone con fotos inclinadas, cuadrículas impresas, documentos reales anonimizados, permisos de cámara, cancelación y memoria disponible.

Para repetir la prueba de imagen tras compilar la PWA y ejecutar `node tool/reader/prepare.mjs`, sirve una copia temporal del lector en local y abre [la prueba](http://127.0.0.1:8123/).

```sh
prueba=$(mktemp -d)
cp -R build/web/reader build/web/reader.js "$prueba/"
cp tool/reader/test_grid.html "$prueba/index.html"
python3 -m http.server 8123 --bind 127.0.0.1 --directory "$prueba"
```

El resultado esperado es **OK 120/120**. Se comprueba cada código por su posición en las dos imágenes. La tipografía y el navegador pueden afectar al resultado.
