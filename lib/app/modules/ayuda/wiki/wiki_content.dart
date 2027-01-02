/// Contenido de la Wiki de ayuda (100% local, sin conexión ni servidores).
///
/// MANTENIMIENTO: cuando se añada o cambie una funcionalidad, hay que
/// crear/actualizar su ficha aquí en el mismo cambio. Ver
/// `docs/wiki-mantenimiento.md`. No documentar como disponible ninguna
/// función que no esté implementada.
///
/// Cada ficha: nombre, descripción, para qué sirve, pantalla, cómo
/// acceder, pasos, ejemplos, opciones, limitaciones, relacionadas
/// (ids de otras fichas) y palabras clave/sinónimos para el buscador.
library;

String normalizeWikiText(String input) {
  const accents = {
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'â': 'a',
    'é': 'e',
    'è': 'e',
    'ë': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'ï': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'ö': 'o',
    'ô': 'o',
    'ú': 'u',
    'ù': 'u',
    'ü': 'u',
    'û': 'u',
    'ñ': 'n',
    'ç': 'c',
  };
  final lower = input.toLowerCase();
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    buffer.write(accents[char] ?? char);
  }
  return buffer.toString().trim();
}

class WikiEntry {
  final String id;
  final String title;
  final String section;
  final String subsection;
  final String description;
  final String paraQueSirve;
  final String pantalla;
  final String comoAcceder;
  final List<String> pasos;
  final List<String> ejemplos;
  final List<String> opciones;
  final List<String> limitaciones;
  final List<String> relacionadas;
  final List<String> keywords;

  const WikiEntry({
    required this.id,
    required this.title,
    required this.section,
    required this.subsection,
    required this.description,
    this.paraQueSirve = '',
    required this.pantalla,
    required this.comoAcceder,
    this.pasos = const [],
    this.ejemplos = const [],
    this.opciones = const [],
    this.limitaciones = const [],
    this.relacionadas = const [],
    this.keywords = const [],
  });

  String get searchableText => normalizeWikiText(
    '$title $section $subsection $description $paraQueSirve $pantalla '
    '$comoAcceder ${pasos.join(' ')} ${ejemplos.join(' ')} '
    '${opciones.join(' ')} ${keywords.join(' ')}',
  );
}

WikiEntry? wikiEntryById(String id) {
  for (final entry in wikiEntries) {
    if (entry.id == id) return entry;
  }
  return null;
}

/// Busca por título, descripción, palabras clave (sinónimos) y contenido.
/// Insensible a mayúsculas y acentos. Ordena por relevancia.
List<WikiEntry> searchWiki(String query) {
  final normalized = normalizeWikiText(query);
  if (normalized.isEmpty) return const [];
  final tokens = normalized.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
  final scored = <(int, WikiEntry)>[];
  for (final entry in wikiEntries) {
    var score = 0;
    final title = normalizeWikiText(entry.title);
    final keywords = normalizeWikiText(entry.keywords.join(' '));
    final haystack = entry.searchableText;
    for (final token in tokens) {
      if (title.contains(token)) score += 10;
      if (keywords.contains(token)) score += 6;
      if (haystack.contains(token)) score += 2;
    }
    if (score > 0) scored.add((score, entry));
  }
  scored.sort((a, b) {
    final byScore = b.$1.compareTo(a.$1);
    return byScore != 0 ? byScore : a.$2.title.compareTo(b.$2.title);
  });
  return [for (final scoredEntry in scored) scoredEntry.$2];
}

/// Términos frecuentes para ofrecer sugerencias sin resultados.
const wikiSuggestions = [
  'mis calendarios',
  'novedades',
  'completar nota',
  'importar calendario',
  'festivos',
  'cumpleaños',
  'categorías',
  'sincronizar',
  'copia de seguridad',
  'widgets',
];

const wikiEntries = <WikiEntry>[
  WikiEntry(
    id: 'calendario-principal',
    title: 'Calendario principal',
    section: 'Pantalla principal',
    subsection: 'Calendario',
    description:
        'Vista mensual, semanal y de agenda. Toca un día para abrir su '
        'popup con turnos y notas, y usa los gestos para cambiar de mes.',
    paraQueSirve:
        'Ver de un vistazo turnos, notas y festivos de cada día y '
        'gestionar el día seleccionado.',
    pantalla: 'Pantalla principal (icono de inicio)',
    comoAcceder: 'Al abrir la app o desde el botón de inicio de Ajustes/Notas.',
    pasos: [
      'Toca un día para seleccionarlo y ver su agenda debajo.',
      'Mantén o toca el día para abrir el popup del día.',
      'Desliza en horizontal sobre el calendario para cambiar de mes.',
      'Mantén pulsado un día para añadir una nota o un turno y activar o desactivar el gesto vertical.',
      'Para pintar turnos locales, elige un tipo y desliza el dedo por los días. Revisa las fechas y pulsa Guardar. Elige un cuadrante local si tienes varios. Copiar conserva el de origen. Se subrayan los días con turnos visibles.',
      'Puedes repetir la selección durante 2, 4 u 8 semanas incluyendo la primera, deshacer y rehacer antes de guardar hasta 180 fechas por lote.',
      'Mantén pulsado un día para aumentar el contraste de los meses contiguos. En el Planificador puedes combinar filtros de búsqueda, revisar cambios locales, ver el resumen de avisos y comprobar cuándo se verificó una copia cifrada.',
      'En Android, abre los avisos del Planificador para revisar recordatorios y actualizar widgets. En la web, cierra la edición antes de aceptar una actualización.',
      'Para mover una nota local sin repetición ni vínculo al calendario del sistema, mantén pulsado su día y elige Mover. Marca la nueva fecha y confirma. Puedes deshacer durante ocho segundos.',
      'Toca los tres puntos de arriba a la derecha o arrástralos hacia la izquierda. Puedes volver a Hoy, elegir Mes, Semana, Año o Agenda, abrir Mis calendarios, exportar a PDF o compartir.',
      'En Mis trabajos filtra los cuadrantes locales durante la sesión. Mis calendarios permite mostrar u ocultar los calendarios compartidos en este dispositivo. En Personalizar elige etiquetas, colores, fondos y la visibilidad de los meses contiguos. Se guarda en este dispositivo. Restablecer aspecto recupera la vista original.',
    ],
    ejemplos: [
      'En modo mes ves los turnos como etiquetas y las notas del día.',
      'Si un día es festivo, su número aparece en rojo y el popup muestra el nombre de la festividad.',
    ],
    opciones: [
      'Vista mensual, semanal o de agenda.',
      'En la semana, los botones compactos de reloj y nota permiten añadir eventos. Los días contiguos de otros meses aparecen atenuados junto con sus turnos y notas.',
      'El resumen de tiempo aparece junto a la fecha de la agenda.',
    ],
    limitaciones: [
      'En Android la vista está pensada para usar el teléfono en vertical y respeta el tamaño de texto del sistema. Los festivos no llevan punto indicador; se distinguen por el número rojo.',
    ],
    relacionadas: ['turnos', 'notas', 'festivos', 'tiempo', 'widgets'],
    keywords: ['inicio', 'portada', 'mes', 'semana', 'agenda', 'dia', 'popup'],
  ),
  WikiEntry(
    id: 'turnos',
    title: 'Turnos',
    section: 'Pantalla principal',
    subsection: 'Turnos',
    description:
        'Los turnos de trabajo se añaden a días concretos, se pueden '
        'mover, copiar, intercambiar y repetir en lote.',
    paraQueSirve:
        'Llevar el cuadrante de turnos calculado sobre el calendario.',
    pantalla: 'Pantalla principal → agenda del día / popup del día',
    comoAcceder:
        'Botón «Turno» en la agenda o «Añadir turno» en el popup del día.',
    pasos: [
      'Selecciona el día y pulsa «Turno».',
      'Elige turno, horas y cuadrante.',
      'Desde la tarjeta del turno (menú ⋮): editar, mover a otro día, duplicar, intercambiar o repetir hasta una fecha.',
    ],
    ejemplos: [
      'Repetir turno de lunes a viernes hasta fin de mes.',
      'Mover un turno nocturno al día siguiente conservando su horario.',
    ],
    opciones: [
      'Editar, mover, duplicar, intercambiar fechas y repetir (diario/semanal) con aviso de conflictos.',
      'Los turnos nocturnos se marcan con «+1 día».',
    ],
    limitaciones: [
      'La repetición en lote tiene un límite de copias por operación.',
      'Si hay solapes, la app pregunta antes de guardar.',
    ],
    relacionadas: ['cuadrantes', 'calendario-principal'],
    keywords: ['trabajo', 'cuadrante', 'horario', 'repetir turno', 'solape'],
  ),
  WikiEntry(
    id: 'cuadrantes',
    title: 'Cuadrantes y turnos personalizados',
    section: 'Pantalla principal',
    subsection: 'Turnos',
    description:
        'Crea tus propios tipos de turno y cuadrantes de rotación para '
        'rellenar los días más rápido.',
    pantalla: 'Crear turno / Crear cuadrante',
    comoAcceder: 'Desde el menú principal: crear turno o crear cuadrante.',
    pasos: [
      'En Tipos de turno pulsa + para crear o toca una fila para editar. Completa el nombre, la abreviatura, el color y el horario. Comprueba la vista previa y pulsa ✓ para guardar. En Android también puedes activar un aviso.',
      'En Cuadrantes, toca una tarjeta para ver el recuento por tipo y los horarios. La fila de colores muestra los primeros turnos en orden de fecha. Usa los tres puntos de la tarjeta para editar o eliminar ese cuadrante.',
      'Al crear un cuadrante, elige las fechas y toca los turnos en orden, incluidos los días libres. Toca un día del ciclo para moverlo, duplicarlo o quitarlo. Puedes deshacer y rehacer cambios y revisar el resultado por semanas.',
      'Al editar, conserva el nombre para actualizar el cuadrante o escribe otro para guardar una copia. Si acortas el periodo, se quitarán los días que queden fuera al actualizar. Los turnos sueltos y los cuadrantes con fechas discontinuas solo se pueden guardar como copia desde este editor.',
      'Pulsa Reconocer cuadrante en Cuadrantes o Reconocer en Crear cuadrante. Sigue las cinco tarjetas para elegir el origen, comprobar la secuencia, asociar turnos, indicar el destino y revisar la vista previa. Elige cámara, foto, PDF, Excel o una rotación guardada. También puedes pegar una tabla.',
      'Amplía la foto con dos dedos y usa la lupa al arrastrar. Si la tabla automática falla, elige Ajustar cuadrícula, delimita las columnas de días sin los nombres y toca tu fila. Para turnos por color, asocia cada muestra a su turno.',
      'Ajusta las cuatro esquinas, selecciona tu fila y confirma el primer día. Revisa cada código y toca los días dudosos para corregirlos. Un signo de interrogación representa un hueco.',
      'Si los turnos se desplazan, toca el primer día incorrecto. Inserta un hueco si falta una celda o elimina el código sobrante. Comprueba el último día. Puedes cambiar varios días y deshacer hasta 40 correcciones. Confirma los avisos de baja confianza.',
      'Comprueba las equivalencias o crea un tipo de turno. Si hay un patrón, Generar hasta permite ampliar la secuencia. El porcentaje mide coincidencias en la fila, no la precisión de la cámara.',
      'Si lees otro documento con fechas consecutivas puedes unir ambos periodos. Compara los ciclos sugeridos. Solo se puede ampliar el principal cuando sea seguro. Revisa ausencias y festivos.',
      'Para recordar una sustitución, toca el día, sustituye todas las apariciones y guarda la plantilla. Al reutilizarla se propone la cuadrícula anterior. Comprueba los límites y la persona antes de aceptar. Puedes comparar los cambios con una fila guardada o con el destino.',
      'Las plantillas son locales. Elige un nombre de cuadrante, revisa los solapamientos y confirma. Los días ya ocupados en el destino se conservan. Puedes deshacer antes de cerrar si el lote no ha cambiado.',
      'Opcionalmente, crea un cuadrante: secuencia de turnos que se repite.',
      'Aplica el cuadrante desde el día de inicio que elijas.',
    ],
    ejemplos: ['Un cuadrante M-T-N-descanso de 4 días.'],
    opciones: ['Turnos sueltos y rotaciones de varios días.'],
    limitaciones: [
      'Los cambios se aplican a partir del día elegido; no reescriben el pasado.',
    ],
    relacionadas: ['turnos'],
    keywords: ['rotacion', 'personalizado', 'tipo de turno', 'plantilla'],
  ),
  WikiEntry(
    id: 'notas',
    title: 'Notas',
    section: 'Notas',
    subsection: 'Gestión de notas',
    description:
        'Crea, edita y elimina notas con título, ubicación, observaciones, '
        'recordatorio y categorías.',
    paraQueSirve: 'Recordar tareas, citas e ideas ligadas a fechas.',
    pantalla: 'Notas (botón «Añadir nota» o «Nota» en la agenda)',
    comoAcceder: 'Botón flotante «Añadir nota» en la lista, o «Nota» en la agenda del día.',
    pasos: [
      'Escribe título y, si quieres, ubicación y observaciones.',
      'Ajusta fecha/hora de inicio y fin.',
      'Elige categorías, marca si es importante y activa un recordatorio si lo necesitas.',
      'En el editor de Notas, guarda con la marca de arriba a la derecha. Si cierras con la X tras hacer cambios, puedes seguir editando o descartarlos.',
      'Toca una nota para consultar sus detalles y cambiar su importancia. Usa el lápiz para editar. El menú de tres puntos permite compartir o eliminar con confirmación.',
    ],
    ejemplos: [
      'Desde Notas, abre ⋮ → Editar varias notas. Elige la acción, marca las notas y revisa la selección. Los cambios afectan a la serie completa.',
      'Después de editar, pulsa Deshacer en el aviso antes de que desaparezca. Si la nota ha vuelto a cambiar, se conserva la edición más reciente.',
      'Desliza una nota a la izquierda para compartirla o enviarla a la papelera. Para recuperarla entra en Notas → ⋮ → Papelera y pulsa Restaurar copia.',
      'La papelera se guarda por cuenta en este dispositivo. La recuperación crea una copia local independiente, sin compartir ni enlazar al calendario del sistema. Los avisos futuros se reactivan en Android.',
      'En el detalle de un día, usa Editar solo esta fecha para personalizar el título y el texto de una repetición. Es un cambio local de la agenda. Los avisos y widgets usan la serie original y la copia general no recoge esas personalizaciones.',
      'En Papelera puedes exportar las copias a JSON para consulta o vaciarlas con confirmación. El archivo puede contener información personal y no se importa como copia de seguridad.',
      'Usa Deshacer al editar o mover un turno en la agenda. En la agenda y el detalle del día también puedes deshacer un borrado mientras esté pendiente de sincronización.',
    ],
    opciones: [
      'Importante, recordatorio (notificación o alarma), recurrencia y categorías.',
      'Ubicación con búsqueda/mapa (ver Ubicación y mapas).',
    ],
    limitaciones: [
      'La papelera no forma parte de la copia JSON. Si eliminas una nota sincronizada, también se elimina del grupo. La papelera local no recupera eliminaciones hechas por otros miembros.',
    ],
    relacionadas: [
      'notas-completar',
      'notas-filtros',
      'notas-categorias',
      'notas-recurrencia',
      'notas-recordatorios',
      'notas-ubicacion',
      'notas-ics',
    ],
    keywords: ['apunte', 'tarea', 'recordatorio nota', 'crear nota'],
  ),
  WikiEntry(
    id: 'notas-completar',
    title: 'Marcar como completada',
    section: 'Notas',
    subsection: 'Gestión de notas',
    description:
        'El botón redondo de la derecha de cada tarjeta marca la nota '
        'como completada (o la devuelve a pendiente) y el cambio se guarda.',
    paraQueSirve: 'Llevar al día las tareas terminadas sin borrarlas.',
    pantalla: 'Lista de notas y agenda del calendario',
    comoAcceder: 'Botón circular a la derecha de la tarjeta de la nota.',
    pasos: [
      'Pulsa el círculo vacío: la nota queda tachada y con el círculo verde.',
      'Las completadas se colocan después de las pendientes.',
      'Pulsa de nuevo el círculo verde para volver a dejarla pendiente.',
    ],
    ejemplos: ['Marcar «Comprar pan» al salir de la tienda.'],
    limitaciones: [
      'Si el guardado fallara, la app avisa con un mensaje en pantalla.',
    ],
    relacionadas: ['notas', 'notas-filtros'],
    keywords: [
      'completada',
      'completar',
      'terminada',
      'hecha',
      'pendiente',
      'check',
      'tachada',
    ],
  ),
  WikiEntry(
    id: 'notas-filtros',
    title: 'Filtros de notas',
    section: 'Notas',
    subsection: 'Búsqueda y filtros',
    description:
        'Busca por texto, muestra solo importantes y/o filtra por '
        'categoría, incluidas las notas sin categoría.',
    paraQueSirve: 'Encontrar rápidamente notas entre muchas.',
    pantalla: 'Lista de notas (cabecera)',
    comoAcceder: 'Encima de la lista: bandera (importantes), buscador y fila de categorías.',
    pasos: [
      'Escribe en «Buscar notas» para filtrar por título.',
      'Pulsa la bandera para ver solo las importantes.',
      'Elige una categoría en los chips; «Sin categoría» muestra las que no tienen ninguna.',
      'Combina la bandera, la categoría y la búsqueda por título. Pulsa Limpiar filtros para volver a ver todas las notas.',
      'La lista muestra primero las pendientes y después las completadas. Cada sección indica cuántas notas coinciden con los filtros.',
      'Reordena las categorías con pulsación larga y arrastre (el orden se guarda).',
    ],
    ejemplos: [
      'Solo importantes de la categoría Trabajo.',
      'Notas sin categoría para clasificarlas luego.',
    ],
    opciones: [
      '«Todas» fija a la izquierda; el resto se desplaza en horizontal.',
      '«Sin categoría» siempre al final de la ruleta.',
    ],
    limitaciones: ['El texto busca en el título de la nota.'],
    relacionadas: ['notas', 'notas-categorias', 'notas-completar'],
    keywords: [
      'buscar',
      'filtrar',
      'importantes',
      'sin categoria',
      'ordenar categorias',
    ],
  ),
  WikiEntry(
    id: 'notas-categorias',
    title: 'Categorías de notas',
    section: 'Notas',
    subsection: 'Organización',
    description:
        'Categorías personalizadas con color: una nota puede tener '
        'varias. Al crear/editar una nota las eliges con chips.',
    paraQueSirve: 'Organizar las notas por temas (Trabajo, Casa, Salud…).',
    pantalla: 'Ajustes → Categorías; selector dentro de cada nota',
    comoAcceder: 'Ajustes → «Categorías», o el selector «Categorías» al crear/editar una nota (botón «Nueva» para crear al momento).',
    pasos: [
      'Crea una categoría con nombre y color (botón «Nueva categoría»).',
      'Edítala con el lápiz para renombrarla o cambiar el color: las notas se actualizan solas.',
      'Elimínala con la papelera: las notas NO se borran, solo pierden esa categoría.',
      'En una nota, marca/desmarca sus categorías con los chips.',
    ],
    ejemplos: [
      'Una nota puede ser a la vez «Trabajo» y «Importante del mes» si creas ambas categorías.',
    ],
    opciones: [
      'Varias categorías por nota, color por categoría.',
      'Las tarjetas muestran las categorías con su punto de color.',
    ],
    limitaciones: [
      'Las categorías son locales de cada dispositivo (no viajan en la sincronización compartida).',
    ],
    relacionadas: ['notas', 'notas-filtros', 'calendario-sistema'],
    keywords: ['etiqueta', 'tema', 'color', 'clasificar', 'etiquetas', 'tags'],
  ),
  WikiEntry(
    id: 'notas-recurrencia',
    title: 'Notas recurrentes',
    section: 'Notas',
    subsection: 'Repetición',
    description:
        'Una nota puede repetirse cada día, semana, mes o año. Las '
        'ocurrencias aparecen en calendario, agenda, lista y widget.',
    paraQueSirve: 'Cumpleaños, pagos o rutinas sin crear la nota cada vez.',
    pantalla: 'Crear/editar nota → «Repetir»',
    comoAcceder: 'En el formulario de nota, selector «Repetir».',
    pasos: [
      'Elige Cada día / Cada semana / Cada mes / Cada año.',
      'Guarda: la serie se expande automáticamente en las vistas.',
      'Al abrir una ocurrencia editas la serie completa.',
    ],
    ejemplos: [
      'El 31 de cada mes pasa al último día si el mes es más corto; el 29 de febrero cae el 28 en años no bisiestos.',
    ],
    limitaciones: [
      'No hay fin de serie ni RRULE avanzado: la serie es abierta (se expande por ventana).',
      'Editar una ocurrencia edita la serie, no solo ese día.',
    ],
    relacionadas: ['notas'],
    keywords: ['repetir', 'recurrente', 'cada semana', 'cumpleanos recurrente'],
  ),
  WikiEntry(
    id: 'notas-recordatorios',
    title: 'Recordatorios y alarmas',
    section: 'Notas',
    subsection: 'Avisos',
    description:
        'Avisa por notificación o con alarma sonora, a la hora de la nota '
        'o unos minutos antes.',
    pantalla: 'Nota → «Recordatorio» · sección Alarmas',
    comoAcceder: 'Al crear/editar una nota pulsa «Recordatorio»; las alarmas creadas se ven en la pantalla de alarmas.',
    pasos: [
      'Activa el recordatorio y elige hora y antelación.',
      'Elige modo: notificación o alarma.',
      'Guarda la nota.',
    ],
    opciones: ['Avisar al instante o N minutos antes.'],
    limitaciones: [
      'Android pide permiso al activar los avisos. Si lo deniegas, la nota queda guardada. Activa las notificaciones en Ajustes del teléfono y vuelve a la app para recuperar avisos futuros.',
      'En el detalle, Pendiente indica que falta programar el aviso, Aproximado que Android puede retrasarlo, Programado que se registró y Vencido que ya pasó la hora.',
      'Toca el aviso para abrir la nota o el día del turno. Para algunas series futuras o de fin de mes se preparan hasta 16 avisos. Vuelve a abrir la app para renovarlos.',
      'Las notas nuevas conservan la hora local del día elegido. Comprueba manualmente las notas antiguas si tenían una hora desplazada.',
    ],
    relacionadas: ['notas'],
    keywords: ['aviso', 'alarma', 'notificacion', 'antes'],
  ),
  WikiEntry(
    id: 'notas-ubicacion',
    title: 'Ubicación y mapas',
    section: 'Notas',
    subsection: 'Ubicación',
    description:
        'El campo Ubicación admite texto libre o elegir sitio con '
        'buscador, mapa, favoritas y recientes. Desde el detalle se abre '
        'en la app de mapas que elijas.',
    paraQueSirve: 'Guardar dónde es algo y llegar con la navegación del móvil.',
    pantalla: 'Crear/editar nota → Ubicación · Detalle de la nota',
    comoAcceder: 'Pulsa el icono de búsqueda del campo Ubicación. En el detalle, toca la ubicación.',
    pasos: [
      'Escribe el texto a mano y listo (sin coordenadas).',
      'O pulsa el buscador: busca una dirección/establecimiento, elige un punto en el mapa OSM, una favorita o una reciente.',
      'En el detalle de la nota toca la ubicación y elige App predeterminada, Google Maps o Waze.',
    ],
    ejemplos: [
      '«Bar Manolo · Calle Mayor 1» buscando el establecimiento.',
      'Una nota antigua con solo texto también se abre en mapas (busca por el texto).',
    ],
    opciones: [
      'Favoritas (estrella) y recientes automáticas.',
      'Si la app de mapas no está instalada, se abre en el navegador.',
    ],
    limitaciones: [
      'El mapa y la búsqueda usan OpenStreetMap (necesitan conexión la primera vez).',
      'Las coordenadas se guardan en el dispositivo; al sincronizar viaja el texto.',
    ],
    relacionadas: ['notas'],
    keywords: [
      'mapa',
      'direccion',
      'navegar',
      'google maps',
      'waze',
      'gps',
      'donde',
    ],
  ),
  WikiEntry(
    id: 'notas-ics',
    title: 'Importar y exportar notas (.ics)',
    section: 'Notas',
    subsection: 'Importación y exportación',
    description:
        'Exporta tus notas a un archivo .ics (iCalendar) e importa .ics '
        'de otras apps como notas.',
    pantalla: 'Lista de notas → menú ⋮',
    comoAcceder: 'Botón ⋮ de la barra superior de Notas: «Importar .ics, ZIP o Google» / «Exportar .ics». Usa «Exportar .ics con avisos» para incluir recordatorios activos de las notas pendientes. El calendario de destino decide si los admite.',
    pasos: [
      'Exportar: elige notas y comparte/descarga el archivo generado.',
      'Selecciona el archivo y comprueba la vista previa antes de importar. Se reconocen zonas horarias conocidas y repeticiones simples por día, semana, mes o año.',
      'En Ajustes → Migrar desde Google Calendar elige fechas y abre un ZIP o ICS. También puedes conectar tu cuenta con permiso de lectura. Trabaja con un calendario de origen cada vez.',
      'Guarda una copia JSON en un lugar privado. Elige la categoría de notas, el cuadrante o un calendario compartido editable. Para convertir turnos selecciona el título original y la plantilla que aporta el horario.',
      'Pulsa Analizar sin guardar. Las repeticiones se convierten en citas independientes del periodo elegido. Revisa las incidencias, duplicados y actualizaciones antes de confirmar.',
      'Para deshacer, abre Historial y deshacer en el mismo destino. Los cambios posteriores bloquean la reversión local. En calendarios compartidos cada cita se procesa por separado y un fallo puede dejar el lote a medias.',
      'Para enviar cambios de una nota vinculada, vuelve a leer Google y pulsa la nube en una edición local compatible. Se pide permiso de escritura. Solo se envían título, lugar y horario. No se sincronizan automáticamente las eliminaciones ni las citas nuevas.',
    ],
    ejemplos: [
      'Exportar citas médicas recibidas en un .ics.',
      'Llevar tus notas a Google Calendar importando el .ics allí.',
    ],
    limitaciones: [
      'Los recordatorios y categorías pueden no conservarse en otros calendarios.',
    ],
    relacionadas: ['notas', 'calendario-sistema'],
    keywords: [
      'icalendar',
      'exportar',
      'importar',
      'archivo',
      'ics',
      'zip',
      'migrar',
      'google calendar',
    ],
  ),
  WikiEntry(
    id: 'tiempo',
    title: 'El tiempo',
    section: 'Utilidades',
    subsection: 'Meteorología',
    description:
        'Previsión gratuita (Open-Meteo, sin clave) para la ubicación '
        'guardada: hoy, próximos días y resumen en la agenda.',
    pantalla: 'Ajustes → El tiempo',
    comoAcceder: 'Ajustes → «El tiempo». La agenda del día también muestra icono, estado y mínima/máxima.',
    pasos: [
      'Abre la pantalla y, si quieres, busca y cambia la ubicación.',
      'Consulta el pronóstico de hasta 16 días.',
    ],
    opciones: ['Ubicación buscable y guardada en la app.'],
    limitaciones: [
      'Necesita conexión para actualizar; la caché dura unas horas.',
    ],
    relacionadas: ['calendario-principal', 'widgets'],
    keywords: ['meteorologia', 'clima', 'lluvia', 'temperatura', 'pronostico'],
  ),
  WikiEntry(
    id: 'festivos',
    title: 'Festivos',
    section: 'Calendario',
    subsection: 'Días festivos',
    description:
        'Lista de festivos nacionales y de tu comunidad autónoma. En el '
        'calendario el número del día va en rojo y su popup muestra el '
        'nombre de la festividad.',
    pantalla: 'Ajustes → Festivos',
    comoAcceder: 'Ajustes → «Festivos». Elige tu comunidad en el desplegable.',
    pasos: [
      'Selecciona tu comunidad autónoma.',
      'La lista muestra los festivos del año en curso (nacionales y autonómicos).',
    ],
    opciones: ['Marca «Autonómico» o «Nacional» en cada festivo.'],
    limitaciones: [
      'Los datos vienen de Nager.Date (gratuito) con caché local; sin conexión pueden faltar los del año si nunca se cargaron.',
      'Son festivos de España.',
    ],
    relacionadas: ['calendario-principal', 'eventos'],
    keywords: ['puente', 'fiesta', 'dia festivo', 'comunidad autonoma'],
  ),
  WikiEntry(
    id: 'eventos',
    title: 'Eventos y cumpleaños',
    section: 'Calendario',
    subsection: 'Eventos anuales',
    description:
        'Tus propios eventos anuales: festivos locales, cumpleaños, '
        'santos y aniversarios, que se repiten cada año en el calendario.',
    pantalla: 'Ajustes → Eventos y cumpleaños',
    comoAcceder: 'Ajustes → «Eventos y cumpleaños» → «Añadir evento anual».',
    pasos: [
      'Escribe el nombre y el tipo (local, cumpleaños, santo, aniversario).',
      'Elige día y mes con el selector de fecha.',
      'Guarda: aparecerá cada año en esa fecha.',
    ],
    ejemplos: [
      'La fiesta del pueblo el 15 de agosto.',
      'Cumple de Ana el 3 de marzo.',
    ],
    limitaciones: [
      'Son anuales: no sirven para un evento de un solo año (para eso usa una nota).',
      'Los festivos de un año concreto no se anualizan aquí.',
    ],
    relacionadas: ['festivos', 'notas-recurrencia'],
    keywords: [
      'cumpleanos',
      'santo',
      'aniversario',
      'local',
      'fiesta del pueblo',
    ],
  ),
  WikiEntry(
    id: 'calendario-sistema',
    title: 'Calendario del sistema: importar y exportar',
    section: 'Integraciones',
    subsection: 'Calendario del sistema',
    description:
        'Importa los eventos del calendario del teléfono (Google, '
        'Outlook, otras apps) como notas y exporta tus notas a ese '
        'calendario. Incluye importación automática opcional.',
    paraQueSirve: 'Vincular Google Calendar sin iniciar sesión dentro de la app: la cuenta ya vive en el teléfono.',
    pantalla: 'Ajustes → Calendario del sistema',
    comoAcceder: 'Ajustes → «Calendario del sistema» → «Dar permiso de calendario». Botón ❓ arriba para la ayuda guiada.',
    pasos: [
      'Concede permiso de lectura para importar. La escritura se solicita al exportar.',
      'Importar: elige periodo (7 días a todo el calendario) y desmarca los calendarios que NO quieras como notas (los de festivos vienen desmarcados).',
      'Al exportar, elige un calendario con permiso de escritura. Los eventos del destino con el mismo título e instante se actualizan para evitar duplicados.',
      'Opcional: activa «Importar automáticamente» y los eventos nuevos se convertirán en notas al abrir la app.',
    ],
    ejemplos: [
      'Traer las citas de Google Calendar como notas con la categoría Importación.',
      'Desmarcar «Fiestas en España» para no importar festivos como notas.',
    ],
    opciones: [
      'Periodo de importación: 7/30/90 días, 6 meses, 1 año o todo (5 años).',
      'Color de cada calendario en el selector.',
      'Al exportar, los eventos que ya existen se editan en vez de duplicarse.',
      'Las notas importadas reciben la categoría Importación (creada una vez).',
    ],
    limitaciones: [
      'Solo Android (en iOS haría falta EventKit, no implementado).',
      'El sistema no ofrece categorías de usuario en los eventos: por eso se asigna Importación.',
      'La auto-importación se ejecuta al abrir la app, no en segundo plano continuo.',
    ],
    relacionadas: ['notas-categorias', 'notas-ubicacion', 'sincronizacion'],
    keywords: [
      'google calendar',
      'outlook',
      'importar eventos',
      'exportar notas',
      'automatico',
      'vincular google',
    ],
  ),
  WikiEntry(
    id: 'novedades',
    title: 'Novedades de Calendario',
    section: 'Ayuda',
    subsection: 'Actualizaciones',
    description: 'Los avisos de novedades se muestran dentro de la app al llegar al calendario después de una actualización con noticias. No necesitan permiso de notificaciones.',
    pantalla: 'Menú → Ayuda → Novedades',
    comoAcceder: 'Pulsa Novedades para volver a abrir el resumen. Sigue los enlaces de esta ficha para ver los pasos de cada función.',
    pasos: [
      'Abre Mis calendarios desde el menú para crear calendarios y elegir quién puede ver o editar cada uno. El icono de usuario te permite consultar tu cuenta o cerrar sesión.',
      'Regístrate sin puntos ni códigos. Puedes seguir acumulando recompensas.',
      'Revisa las altas, cambios y bajas antes de restaurar una copia.',
      'En Android, comprueba los avisos pendientes y abre fechas desde los widgets.',
    ],
    limitaciones: [
      'El aviso automático se muestra una vez por edición y dispositivo. Al instalar desde cero verás primero la bienvenida. Borrar los datos del navegador también borra el historial del aviso.',
    ],
    relacionadas: [
      'sincronizacion',
      'permisos',
      'agenda-compartida',
      'cuenta-recompensas',
      'backup',
      'notas-recordatorios',
      'widgets',
      'pwa',
    ],
    keywords: ['popup', 'actualizar', 'version', 'aviso', 'cambios'],
  ),
  WikiEntry(
    id: 'sincronizacion',
    title: 'Mis calendarios y cuenta',
    section: 'Integraciones',
    subsection: 'Sincronización',
    description: 'Puedes consultar varios calendarios en una sola agenda. Cada calendario nuevo comienza privado en tu cuenta y tiene su propio color y permisos.',
    pantalla: 'Menú → Mis calendarios',
    comoAcceder: 'Usa Ajustes → Registro o Login. Puedes registrarte sin ver anuncios. Para usar la misma cuenta en otro dispositivo inicia sesión con el mismo correo.',
    pasos: [
      'Si olvidas la contraseña, pulsa He olvidado mi contraseña. Pide el enlace en el navegador y ábrelo en ese mismo navegador. Escribe dos veces la contraseña nueva de al menos 8 caracteres. Vuelve a Calendario e inicia sesión.',
      'Pulsa el icono de usuario de arriba para consultar el correo, ver tu cuenta o cerrar sesión.',
      'En Calendarios, pulsa Nuevo calendario, escribe el nombre y elige un color. Repite para Trabajo, Personal y Familia.',
      'En Personas y grupos, invita a quien quieras. Cuando acepte, abre uno de tus calendarios y usa Gestionar acceso. En Ver como yo puedes elegir una persona o grupo para comprobar qué calendarios compartes.',
      'Abre cada calendario y activa Mostrar en mi agenda para verlo en este dispositivo. El icono del ojo tachado indica que está oculto. Ocultarlo conserva los permisos de los demás.',
      'Desliza la lista hacia abajo o pulsa Actualizar para consultar los últimos cambios.',
      'Los turnos compartidos muestran el color enviado para cada día. Al abrir un calendario invitado visible se crean los tipos que faltan en este dispositivo. Las plantillas se conservan aunque ocultes el calendario.',
      'En los calendarios nuevos, cambia el color desde Tipos de turno para personalizar tu vista. Si modificas una plantilla que también usas en tus cuadrantes locales, esos turnos se actualizarán como de costumbre.',
      'Copiar crea eventos independientes. Vincular envía altas y modificaciones del cuadrante desde este dispositivo mientras la app está abierta y el calendario visible. Revisa las diferencias antes de confirmar. Los borrados locales no eliminan turnos compartidos.',
      'En cada calendario puedes personalizar nombre y color, activar avisos en la agenda, consultar el historial y guardar plantillas. Con permiso de edición puedes restaurar eventos en la papelera.',
      'En Gestionar acceso, el propietario puede limitar quién crea, edita o elimina eventos. En Sincronización puedes revisar conflictos y reintentar envíos. Reconstruir la caché conserva los pendientes.',
      'Para el cuadrante local ya vinculado y los códigos antiguos de 12 caracteres, abre Sincronización anterior. Allí también puedes elegir qué notas enviar y resolver conflictos.',
    ],
    limitaciones: [
      'Ocultar un calendario solo cambia tu vista. Para retirar permisos abre Gestionar acceso.',
      'Para activar el acceso sin conexión, abre Sincronización en Mis calendarios y visita los meses que necesitas. La copia se puede consultar durante 24 horas desde la última comprobación. Los pendientes permanecen en el dispositivo hasta enviarlos o descartarlos.',
    ],
    relacionadas: [
      'permisos',
      'agenda-compartida',
      'cuenta-recompensas',
      'pwa',
      'backup',
    ],
    keywords: [
      'sincronizar',
      'supabase',
      'login',
      'registro',
      'familia',
      'trabajo',
      'otro movil',
      'nube',
      'colores',
    ],
  ),
  WikiEntry(
    id: 'permisos',
    title: 'Invitar personas y gestionar permisos',
    section: 'Integraciones',
    subsection: 'Mis calendarios',
    description: 'El propietario decide quién puede ver o editar cada calendario. Un editor puede crear, cambiar y eliminar eventos compartidos.',
    pantalla: 'Mis calendarios → Personas y grupos',
    comoAcceder: 'Pulsa Invitar persona y asigna un nombre para reconocer a quien recibirá el código.',
    pasos: [
      'Envía el código en privado. La primera cuenta que lo acepte quedará vinculada. Solo sirve una vez y caduca en 48 horas.',
      'La otra persona debe entrar con su propia cuenta y pulsar Aceptar código personal. Comprueba con ella los primeros ocho caracteres del ID que aparece en Cuenta antes de dar acceso.',
      'Pulsa Nuevo grupo y marca a los integrantes. Recibirán todos los permisos del grupo, incluidos los que ya tenía.',
      'Abre un calendario y entra en Gestionar acceso. Elige Puede ver o Puede editar para cada grupo o persona.',
      'Usa Ver como… para comprobar qué calendarios tuyos tiene asignados. Vuelve a Ver como yo para hacer cambios.',
      'Debajo del permiso efectivo aparecen sus orígenes. Para retirar el acceso selecciona Sin asignar y revisa también los grupos y los miembros anteriores. Si retiras un miembro anterior se invalida el código antiguo del calendario.',
    ],
    ejemplos: [
      'Da a Familia permiso para editar Familia y ver Personal. Asigna Trabajo solo al grupo de compañeros. Tú podrás ver los tres.',
    ],
    limitaciones: [
      'Los permisos se suman. Un permiso individual de lectura no anula la edición concedida por un grupo. Retirar acceso no elimina copias independientes ya guardadas.',
    ],
    relacionadas: ['sincronizacion', 'agenda-compartida'],
    keywords: [
      'grupo',
      'compartir',
      'invitacion',
      'codigo',
      'revocar',
      'solo lectura',
      'ver como',
      'privacidad',
    ],
  ),
  WikiEntry(
    id: 'agenda-compartida',
    title: 'Añadir turnos y notas a un calendario compartido',
    section: 'Integraciones',
    subsection: 'Mis calendarios',
    description: 'Elige dónde guardar cada evento. Los demás miembros podrán consultarlo desde su cuenta según sus permisos.',
    pantalla: 'Agenda del día → Añadir nota o turno → Guardar en',
    comoAcceder: 'Selecciona el día. Si tienes calendarios editables también puedes elegir el destino desde los botones de turno y nota.',
    pasos: [
      'En una nota del dispositivo usa Repetir para elegir cada día, semana, mes o año. Al guardar verás la fecha de inicio. Si eliges un calendario en línea, se guarda una sola fecha.',
      'Al añadir un turno se revisan los cruces de horario, incluidos los que pasan de medianoche. En línea se revisan los turnos visibles ya cargados del calendario elegido.',
      'En Guardar en elige Agenda del dispositivo o un calendario en línea donde puedas editar. Si eliges un calendario en línea, las personas con acceso verán el evento y no se creará otra copia local.',
      'Elige un tipo de turno o escribe la nota. Pulsa Añadir a la derecha para confirmar o la X a la izquierda para cerrar. Los turnos locales se agrupan en Turnos sueltos para conservar el historial.',
      'Pulsa un evento para consultarlo. Si puedes editarlo, los cambios y la eliminación afectan a todos los participantes.',
      'Para llevar datos locales al calendario, abre Mis calendarios, elige el destino y pulsa Copiar un cuadrante o notas. Revisa la selección antes de confirmar.',
    ],
    limitaciones: [
      'La copia es independiente. Repetirla no actualiza los registros ya copiados. Las notas incluyen texto y ubicación. De las series se copia la fecha inicial.',
      'Los widgets, alarmas personales, recurrencias y copias JSON pertenecen a la agenda local.',
      'Si alguien cambia el evento mientras lo editas, vuelve a cargar la agenda antes de intentarlo otra vez.',
    ],
    relacionadas: ['sincronizacion', 'permisos', 'turnos', 'notas'],
    keywords: [
      'destino',
      'copiar',
      'cuadrante',
      'duplicados',
      'compartir',
      'conflicto',
    ],
  ),
  WikiEntry(
    id: 'pwa',
    title: 'Calendario en iPhone y navegador',
    section: 'Ayuda',
    subsection: 'Instalación',
    description: 'La versión web instalable permite consultar la agenda local sin conexión después de la primera carga completa.',
    pantalla: 'Safari → Compartir → Añadir a pantalla de inicio',
    comoAcceder: 'Abre Calendario con conexión y añade la aplicación a la pantalla de inicio. Abre el nuevo icono y deja que se complete la carga.',
    pasos: [
      'Abre Menú → Planificador. En el móvil, pulsa Ver todas las secciones o usa Hoy, Buscar y Avisos. En Hoy puedes anotar un turno o una nota. En Buscar selecciona el año y el calendario que quieras consultar.',
      'En Jornada y permisos configura tu objetivo y los días disponibles. Comparar busca huecos entre las agendas visibles. Revisa los horarios antes de confirmar un cambio de turno.',
      'Las series, permisos, suscripciones ICS y adjuntos se guardan en este dispositivo. Para verlos en tus otros dispositivos inicia sesión y activa Sincronizar mi Planificador en Conexión y copias en cada uno. Los enlaces privados y adjuntos también se subirán a tu cuenta. No se incluyen en la copia general.',
      'Si cambiaste el Planificador en dos dispositivos sin conexión, abre Revisar y sincronizar Planificador y exporta ambas versiones antes de elegir cuál conservar.',
      'Para recibir notificaciones en iPhone, abre Calendario desde la pantalla de inicio, inicia sesión y activa Avisos de Calendario en Ajustes. En Planificador → Avisos pulsa Programar y renovar avisos. Abre el Planificador semanalmente y tras editar la agenda para renovar los horarios. Desactiva los avisos antes de cambiar de cuenta en un dispositivo compartido.',
      'Para intercambiar turnos en línea, elige dos fechas del mismo calendario y un contacto con permiso de edición. La otra persona revisa la solicitud en Cambios de turno.',
      'En Archivos e importación revisa las fechas y horas detectadas antes de guardar. Para leer una foto o PDF en la PWA necesitas conexión la primera vez.',
      'En Conexión y copias puedes cifrar la agenda y exportar notas o turnos al descifrar. Guarda la contraseña por separado. Los archivos exportados tras descifrar se pueden leer sin clave.',
      'Cuando aparezca una nueva versión, guarda tus cambios, cierra las demás ventanas de Calendario y pulsa Actualizar. También puedes pulsar Más tarde y cerrar todas las ventanas para actualizar al volver a abrir.',
      'Consulta Ayuda → Novedades para repasar los cambios.',
    ],
    limitaciones: [
      'Las animaciones de ayuda se descargan al abrirlas. Los calendarios en línea requieren conexión. Los widgets y la integración con el calendario de Android no están disponibles en la web.',
      'Antes de borrar los datos del sitio guarda una copia JSON. Los datos locales pueden ser distintos entre navegadores y dispositivos.',
    ],
    relacionadas: ['novedades', 'backup', 'sincronizacion'],
    keywords: [
      'pwa',
      'ios',
      'iphone',
      'safari',
      'offline',
      'sin internet',
      'actualizar',
    ],
  ),
  WikiEntry(
    id: 'cuenta-recompensas',
    title: 'Recompensas opcionales',
    section: 'Integraciones',
    subsection: 'Acceso',
    description: 'Puedes acumular puntos sin que sean necesarios para crear tu cuenta o iniciar sesión.',
    pantalla: 'Menú → Recompensas en Android',
    comoAcceder:
        'Abre Recompensas para consultar el saldo y la actividad reciente.',
    pasos: [
      'Si quieres conseguir puntos, pulsa Ver y completa un vídeo recompensado.',
      'Comprueba los puntos obtenidos en Actividad reciente.',
    ],
    limitaciones: [
      'Los vídeos requieren consentimiento para los anuncios personalizados. Puedes registrarte sin verlos.',
    ],
    relacionadas: ['sincronizacion', 'privacidad-anuncios', 'novedades'],
    keywords: [
      'videos',
      'puntos',
      'codigo de acceso',
      'premium',
      'gratis',
      'mes',
    ],
  ),
  WikiEntry(
    id: 'informes',
    title: 'Informes y exportación PDF o CSV',
    section: 'Utilidades',
    subsection: 'Informes',
    description: 'Consulta los días y horas de turno, su distribución y la estimación salarial.',
    pantalla: 'Ajustes → Exportar Pdf',
    comoAcceder: 'Menú → Informes o Ajustes → Exportar Pdf.',
    pasos: [
      'Elige mes, año o rango de fechas. Si hay registros del mes anterior, la vista mensual compara las horas de ambos meses.',
      'Pulsa Exportar informe PDF o CSV y elige el formato.',
    ],
    limitaciones: [
      'Necesita la app abierta para generar el archivo en el momento.',
    ],
    relacionadas: ['notas-ics', 'backup'],
    keywords: ['pdf', 'informe', 'imprimir', 'exportar'],
  ),
  WikiEntry(
    id: 'backup',
    title: 'Copia de seguridad y restauración',
    section: 'Utilidades',
    subsection: 'Backup',
    description:
        'Copia manual de tus datos locales (turnos y notas) para '
        'restaurar si cambias de móvil o reinstalas.',
    pantalla: 'Ajustes → Backup',
    comoAcceder: 'Ajustes → «Backup».',
    pasos: [
      'Exporta la copia y guárdala en un lugar seguro (nube o PC).',
      'Elige el archivo JSON y revisa las altas, los cambios y las bajas antes de continuar. Si hay una sincronización en curso, espera a que termine.',
      'Para deshacer la última restauración, vuelve a restaurar y elige Recuperar el estado anterior a la última restauración.',
    ],
    limitaciones: [
      'La restauración sustituye los datos locales sin generar borrados para el grupo. La copia interna anterior no sustituye a una copia externa. Los calendarios nuevos en línea no forman parte del JSON.',
      'Las categorías definidas viajan con las notas, pero consérvalas también en Ajustes → Categorías.',
    ],
    relacionadas: ['sincronizacion', 'informes'],
    keywords: [
      'copia',
      'restaurar',
      'recuperar',
      'cambiar de movil',
      'exportar datos',
    ],
  ),
  WikiEntry(
    id: 'widgets',
    title: 'Widgets de pantalla de inicio',
    section: 'Utilidades',
    subsection: 'Widgets',
    description:
        'Widgets del móvil en varios tamaños: Calendario (día, semana, '
        'mes y redimensionable) y Notas (pequeño, mediano, grande y redimensionable).',
    pantalla: 'Pantalla de inicio del teléfono',
    comoAcceder: 'Mantén pulsada la pantalla de inicio → Widgets → Calendario y elige tamaño.',
    pasos: [
      'Elige Calendario día (turnos y notas de hoy), semana o mes.',
      'O elige un tamaño de Notas para ver las próximas.',
      'Pulsa un día o una nota del widget para abrirlo directamente.',
    ],
    opciones: [
      'Los festivos se ven por el número en rojo y las notas por su punto.',
      'Si hay espacio, el calendario muestra la última previsión guardada. En tamaños pequeños se da prioridad a los días, turnos y notas.',
    ],
    limitaciones: [
      'Si Android indica que no se puede cargar el widget tras actualizar, abre Calendario. Si sigue igual, quita solo el widget de la pantalla de inicio y vuelve a añadirlo. Tus datos se conservan.',
      'Se actualizan tras cambios locales, restauraciones y sincronización. Muestran la agenda local de Android.',
    ],
    relacionadas: ['calendario-principal', 'notas', 'tiempo'],
    keywords: [
      'pantalla de inicio',
      'escritorio',
      'acceso directo',
      'widget calendario',
      'widget notas',
    ],
  ),
  WikiEntry(
    id: 'ajustes',
    title: 'Ajustes: tema e idioma',
    section: 'Configuración',
    subsection: 'Ajustes generales',
    description: 'Tema claro/oscuro, idioma de la interfaz y accesos a Cuenta, Categorías y Calendario del sistema.',
    pantalla: 'Ajustes',
    comoAcceder: 'Desde el menú principal o el icono de inicio de Notas.',
    pasos: [
      'En General, toca la fila Tema para alternar entre claro y oscuro. La aplicación recuerda tu elección.',
      'Idioma: abre «Idioma» y elige el disponible.',
    ],
    opciones: [
      'En Cuenta puedes iniciar sesión o registrarte. Con sesión iniciada, toca tu correo para ver tu cuenta o abre Mis calendarios.',
      'En Calendario puedes gestionar categorías, festivos, eventos, cumpleaños y tiempo. En Android también puedes conectar el calendario del sistema.',
      'Datos y copias reúne Backup, la migración desde Google Calendar y la exportación a PDF.',
      'En Avisos puedes consultar las notificaciones de la PWA cuando están disponibles. Los ajustes de alarma todavía no están activos.',
      'Sobre Nosotros incluye la política de privacidad. En Android también puedes revisar las opciones de consentimiento de anuncios.',
    ],
    limitaciones: [
      'El idioma disponible depende de las traducciones incluidas (ES/EN/AR).',
    ],
    relacionadas: ['notas-categorias', 'calendario-sistema', 'sincronizacion'],
    keywords: ['oscuro', 'claro', 'idioma', 'tema', 'configuracion'],
  ),
  WikiEntry(
    id: 'privacidad-anuncios',
    title: 'Privacidad y anuncios',
    section: 'Configuración',
    subsection: 'Privacidad',
    description:
        'Los anuncios usan tu consentimiento de privacidad (UMP). Puedes '
        'revisarlo en «Opciones de privacidad». Los vídeos de recompensas '
        'exigen consentimiento para anuncios personalizados.',
    pantalla: 'Ajustes → Opciones de privacidad',
    comoAcceder: 'Ajustes → «Opciones de privacidad».',
    pasos: [
      'Si un vídeo de recompensas sale desactivado, abre Opciones de privacidad y acepta anuncios personalizados.',
      'El intersticial del menú aparece cada 7 entradas al menú.',
    ],
    limitaciones: [
      'El consentimiento para anuncios personalizados se necesita para ver vídeos de recompensas. El registro es independiente.',
    ],
    relacionadas: ['cuenta-recompensas'],
    keywords: ['consentimiento', 'cookies', 'gdpr', 'ump', 'personalizados'],
  ),
  WikiEntry(
    id: 'ayuda-tutoriales',
    title: 'Ayuda, tutoriales y contacto',
    section: 'Ayuda',
    subsection: 'Tutoriales y contacto',
    description:
        'Resumen de bienvenida, videotutoriales, envío de feedback, '
        'calificación en Play Store y contacto.',
    pantalla: 'Ayuda',
    comoAcceder: 'Desde el menú principal → Ayuda.',
    pasos: [
      '«Resumen»: repite el tutorial de primera instalación.',
      '«Videotutoriales» muestra ejemplos en vídeo del uso de la app.',
      'En Escribir un comentario, pulsa Preparar correo y confirma el envío en tu aplicación de correo. También puedes copiar el texto.',
    ],
    opciones: ['Calificar la app en Play Store.'],
    limitaciones: [
      'Los videotutoriales pueden requerir conexión si se alojan en línea.',
    ],
    relacionadas: ['wiki'],
    keywords: ['tutorial', 'video', 'ayuda', 'contacto', 'error', 'feedback'],
  ),
  WikiEntry(
    id: 'wiki',
    title: 'Wiki de ayuda',
    section: 'Ayuda',
    subsection: 'Documentación',
    description:
        'Esta documentación local y consultable: índice por secciones, '
        'buscador con sinónimos y fichas paso a paso de cada función.',
    paraQueSirve:
        'Resolver dudas sin conexión y descubrir funciones que no conocías.',
    pantalla: 'Ayuda → Wiki de ayuda',
    comoAcceder: 'Ayuda → «Consultar la Wiki», o los iconos ❓ de las pantallas con ayuda contextual.',
    pasos: [
      'Busca por palabra (sin importar acentos) o navega por el índice.',
      'Abre una ficha y sigue «Relacionadas» para saltar entre temas.',
      'Vuelve al índice con el botón de lista de la ficha.',
    ],
    opciones: ['Resultados con título, sección y descripción breve.'],
    limitaciones: [
      'Funciona sin conexión ni cuentas; el contenido vive dentro de la app.',
    ],
    relacionadas: ['ayuda-tutoriales'],
    keywords: ['manual', 'documentacion', 'buscar ayuda', 'guia'],
  ),
];
