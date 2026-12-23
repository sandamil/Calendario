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
      'Cambia el modo (mes/semana/agenda) con el selector de vista.',
    ],
    ejemplos: [
      'En modo mes ves los turnos como etiquetas y las notas del día.',
      'Si un día es festivo, su número aparece en rojo y el popup muestra el nombre de la festividad.',
    ],
    opciones: [
      'Vista mensual, semanal o de agenda.',
      'Botones «Turno» y «Nota» en la agenda del día seleccionado.',
      'El resumen de tiempo aparece junto a la fecha de la agenda.',
    ],
    limitaciones: [
      'Los festivos no llevan punto indicador; se distinguen por el número rojo.',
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
      'Crea un tipo de turno (nombre, horas y color).',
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
    pantalla: 'Notas (botón «Añade Nota» o «Nota» en la agenda)',
    comoAcceder: 'Botón flotante «Añade Nota» en la lista, o «Nota» en la agenda del día.',
    pasos: [
      'Escribe título y, si quieres, ubicación y observaciones.',
      'Ajusta fecha/hora de inicio y fin.',
      'Elige categorías, marca si es importante y activa un recordatorio si lo necesitas.',
      'Pulsa «Añadir»/«Guardar».',
    ],
    ejemplos: [
      'Desliza una nota a la izquierda para compartirla o eliminarla.',
      'Toca una nota para abrir su detalle.',
    ],
    opciones: [
      'Importante, recordatorio (notificación o alarma), recurrencia y categorías.',
      'Ubicación con búsqueda/mapa (ver Ubicación y mapas).',
    ],
    limitaciones: [
      'El deslizamiento muestra compartir y eliminar con confirmación.',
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
      'Escribe en «Buscar notas» para filtra por título.',
      'Pulsa la bandera para ver solo las importantes.',
      'Elige una categoría en los chips; «Sin categoría» muestra las que no tienen ninguna.',
      'Combina bandera + categoría + búsqueda a la vez.',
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
      'En Android pueden hacer falta los permisos de notificaciones y alarmas exactas.',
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
    comoAcceder: 'Botón ⋮ de la barra superior de Notas: «Importar .ics» / «Exportar .ics».',
    pasos: [
      'Exportar: elige notas y comparte/descarga el archivo generado.',
      'Importar: selecciona un .ics del teléfono y confirma.',
    ],
    ejemplos: [
      'Exportar citas médicas recibidas en un .ics.',
      'Llevar tus notas a Google Calendar importando el .ics allí.',
    ],
    limitaciones: [
      'Los recordatorios y categorías pueden no conservarse en otros calendarios.',
    ],
    relacionadas: ['notas', 'calendario-sistema'],
    keywords: ['icalendar', 'exportar', 'importar', 'archivo', 'ics'],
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
      'Concede el permiso de calendario.',
      'Importar: elige periodo (7 días a todo el calendario) y desmarca los calendarios que NO quieras como notas (los de festivos vienen desmarcados).',
      'Exportar: tus notas próximas y recurrentes se crean/actualizan en el sistema sin duplicar.',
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
    id: 'sincronizacion',
    title: 'Sincronización y cuenta',
    section: 'Integraciones',
    subsection: 'Sincronización',
    description:
        'Calendario compartido con cuenta de correo: turnos y notas se '
        'sincronizan entre tus dispositivos y con las personas invitadas.',
    paraQueSirve: 'Compartir el cuadrante con familia o compañeros.',
    pantalla: 'Ajustes → Cuenta / Login / Registro',
    comoAcceder: 'Sin sesión: «Login» o «Registro». Con sesión: «Cuenta» muestra email, tu calendario compartido y los miembros.',
    pasos: [
      'Regístrate con un correo (sin contraseña de Google).',
      'Crea o únete a un calendario compartido con invitación.',
      'Los cambios se suben solos; si hay conflicto eliges qué copia conservar.',
    ],
    opciones: ['Ver miembros y rol, salir de la cuenta.'],
    limitaciones: [
      'Notas personales como categorías, recurrencia, completadas y coordenadas son locales por dispositivo.',
      'Para usar la sincronización hay que tener acceso activo (ver Recompensas y acceso).',
    ],
    relacionadas: ['cuenta-recompensas', 'calendario-sistema'],
    keywords: [
      'compartir',
      'supabase',
      'nube',
      'invitar',
      'familia',
      'discos',
      'otro movil',
    ],
  ),
  WikiEntry(
    id: 'cuenta-recompensas',
    title: 'Recompensas y acceso mensual',
    section: 'Integraciones',
    subsection: 'Acceso',
    description:
        'El acceso a la sincronización se renueva cada 30 días viendo '
        'vídeos recompensados (50 puntos al mes) o con un código del administrador.',
    pantalla: 'Sincronización (panel bloqueado) / Recompensas',
    comoAcceder: 'Al intentar entrar en Sincronización sin acceso activo.',
    pasos: [
      'Acepta los anuncios personalizados en «Opciones de privacidad» (sin ese consentimiento no se pueden ver los vídeos).',
      'Mira vídeos recompensados hasta llegar a 50 puntos en el periodo de 30 días.',
      'El código de acceso aparece cuando completas el periodo; los códigos del administrador no caducan.',
    ],
    limitaciones: [
      'Si no renuevas, pierdes el acceso hasta volver a ganarlo (tus datos locales no se borran).',
      'Sin consentimiento personalizado, el botón de vídeo sale desactivado y avisa.',
    ],
    relacionadas: ['sincronizacion', 'privacidad-anuncios'],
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
    title: 'Informes y exportar PDF',
    section: 'Utilidades',
    subsection: 'Informes',
    description: 'Genera informes en PDF de tus turnos y notas para imprimir o compartir.',
    pantalla: 'Ajustes → Exportar Pdf',
    comoAcceder: 'Ajustes → «Exportar Pdf».',
    pasos: [
      'Abre Informes y genera el PDF del periodo que elijas.',
      'Compártelo o guárdalo desde el documento generado.',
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
      'Para restaurar: impórtala desde Backup en el dispositivo destino.',
    ],
    limitaciones: [
      'La restauración reemplaza los datos actuales del dispositivo: haz copia antes si dudas.',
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
        'mes y redimensionable) y Notas (pequeño, mediano y grande).',
    pantalla: 'Pantalla de inicio del teléfono',
    comoAcceder: 'Mantén pulsada la pantalla de inicio → Widgets → Calendario y elige tamaño.',
    pasos: [
      'Elige Calendario día (turnos y notas de hoy), semana o mes.',
      'O elige un tamaño de Notas para ver las próximas.',
      'Toca el widget para abrir la app.',
    ],
    opciones: [
      'Los festivos se ven por el número en rojo y las notas por su punto.',
      'El widget de calendario muestra el tiempo cacheado si está disponible.',
    ],
    limitaciones: [
      'Tras reinstalar la app hay que volver a colocar los widgets.',
      'Se actualizan periódicamente y al abrir la app.',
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
      'Tema: alterna claro/oscuro con el icono de la fila Tema.',
      'Idioma: abre «Idioma» y elige el disponible.',
    ],
    opciones: [
      'Categorías (gestionar), Festivos/Eventos, Tiempo, Calendario del sistema, Backup, Cuenta.',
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
      'Sin consentimiento personalizado no hay vídeos de recompensas ni código de acceso ganado.',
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
      '«Videotutoriales»: ejemplos en vídeo del uso de la app.',
      '«Enviar Feedback» / email / Twitter para dudas y avisos de errores.',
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
