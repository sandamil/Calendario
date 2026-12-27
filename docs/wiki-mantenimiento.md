# Wiki de ayuda: mantenimiento

La Wiki integrada en la app (Ayuda → Consultar la Wiki) es **local**:
no necesita conexión, servidores ni cuentas. Cada ficha vive en
`lib/app/modules/ayuda/wiki/wiki_content.dart`, separada del código de
interfaz (`wiki_screen.dart`) para poder editarla sin tocar pantallas.

## Regla de sincronización

Cualquier funcionalidad nueva o modificada **debe** venir con su ficha
creada/actualizada en el mismo cambio. Una ficha describe solo lo que
la app hace de verdad en esa versión: nada de documentar funciones
pendientes como disponibles.

## Añadir una ficha

1. Añade una entrada a `wikiEntries` con un `id` único en minúsculas
   con guiones (p. ej. `notas-categorias`).
2. Rellena como mínimo: `title`, `section`, `subsection`,
   `description`, `pantalla` y `comoAcceder`. Completa el resto de
   campos (`pasos`, `ejemplos`, `opciones`, `limitaciones`) cuando
   aplique; la ficha solo muestra las secciones con contenido.
3. Añade `keywords` con sinónimos (el buscador ignora acentos y
   mayúsculas, así que «cumpleanos» encuentra «cumpleaños»).
4. Enlázala desde `relacionadas` de fichas vecinas (y al revés).
5. Si la pantalla tiene un botón «❓» contextual, que abra su ficha con
   `openWikiEntry(context, 'tu-id')` en vez de crear textos paralelos.
6. Ejecuta `flutter test test/ayuda/wiki_content_test.dart`: valida que
   no haya ids duplicados, que toda relación apunte a una ficha
   existente y que el buscador encuentra las fichas por sus sinónimos.

## Actualizar una ficha

Edita los campos de la ficha existente (no crees una segunda para la
misma función). Si una función deja de estar disponible, retírala de
la Wiki en el mismo cambio, no la dejes documentada.

## Avisos de actualización

Edita el resumen en `lib/app/modules/ayuda/views/release_news.dart`, incrementa `ReleaseNews.edition` y actualiza la ficha `novedades` y las fichas relacionadas. Una edición corresponde a un aviso y es independiente del número de versión del paquete. Sin incrementar la edición, quienes hayan visto el aviso no lo recibirán otra vez.

Los datos se guardan por instalación o navegador. Se omite la primera visita con tutorial. Ayuda → Novedades permite consultarlo de nuevo. No se envían notificaciones externas y el texto se distribuye con el cliente. Comprueba el comportamiento con `flutter test test/ayuda`.
