# Política de privacidad de Calendario

**Última actualización:** 23 de diciembre de 2026.

> **[PENDIENTE DE COMPLETAR POR EL PROPIETARIO: identidad legal y domicilio del responsable.]**
> **[PENDIENTE DE COMPLETAR POR EL PROPIETARIO: plazo o criterio de conservación de los registros de los proveedores, si aplica.]**
> **[PENDIENTE DE COMPLETAR POR EL PROPIETARIO: validar este texto con asesoría especializada antes de distribuir la aplicación.]**

## 1. Responsable y contacto

- Aplicación: Calendario (turnos, cuadrantes y notas).
- Desarrollador/marca: AJATSoft.
- Contacto de privacidad: ajatsoft@gmail.com.
- Responsable legal: **[PENDIENTE DE COMPLETAR POR EL PROPIETARIO: nombre o razón social y domicilio del titular]**.

## 2. Uso local sin cuenta

Calendario puede utilizarse sin crear una cuenta. En ese modo, los turnos,
cuadrantes, notas, recordatorios y preferencias se guardan
**exclusivamente en el dispositivo** (bases de datos locales SQLite y
preferencias del sistema). La app nunca envía esos datos a ningún servidor
mientras no actives la sincronización opcional de la sección 3.

Algunas funciones en línea reciben solo la consulta necesaria para
funcionar, sin datos de tu calendario:

- **El tiempo** (Open-Meteo): envía las coordenadas de la ubicación
  elegida para pedir el pronóstico. Open-Meteo es gratuito y no requiere
  cuenta.
- **Festivos de España** (Nager.Date): consulta pública por país y año;
  no se envía ningún dato personal.
- **Búsqueda de ubicaciones y mapa** (OpenStreetMap/Nominatim): al buscar
  una dirección se envía el texto de búsqueda; al mostrar el mapa se
  descargan teselas (tiles) desde servidores de OpenStreetMap.
- **Publicidad** (Google Mobile Ads/AdMob): ver sección 4.

Las copias de seguridad que exportes se guardan en el destino que elijas
y quedan bajo tu control.

## 3. Cuenta y sincronización opcional (Supabase)

Si utilizas calendarios en línea o compartes un cuadrante, la aplicación utiliza
**Supabase** (autenticación por correo electrónico, base de datos
PostgreSQL con reglas de acceso por usuario/grupo y actualizaciones en
tiempo real). **No** se utiliza Firebase Authentication ni Cloud
Firestore para la cuenta ni para los datos compartidos.

Se transmiten y almacenan en Supabase, para los calendarios en línea, incluidos los privados:

- Correo electrónico de la cuenta e identificador interno de usuario.
- Pertenencia al grupo/calendario compartido (miembros y rol).
- Nombre del calendario compartido.
- **Turnos** del cuadrante: fecha, título, descripción, horas de inicio
  y fin, color y cuadrante.
- **Notas del calendario compartido:** título, contenido, ubicación
  (texto), fechas de inicio y fin, si es importante y modo de
  notificación.
- Hash del código de invitación anterior, nombres asignados a personas y grupos, permisos y colores.
- Códigos personales guardados en una tabla privada. Caducan en 48 horas y se invalidan al usarlos o reemplazarlos. La primera cuenta que acepte el código queda vinculada.

Los nuevos calendarios requieren conexión. Ocultar un calendario solo cambia la vista del dispositivo. Retirar permisos no elimina las copias independientes que un destinatario ya haya guardado.

La sincronización anterior, una vez configurada por el usuario, **se reanuda
automáticamente al abrir la aplicación** y sube los cambios locales con
un breve retardo (debounce); las actualizaciones de otros dispositivos
llegan en tiempo real. Si hay un conflicto de versiones, la app no
sobreescribe a ciegas: conserva la copia local o compartida según la
opción de resolución que elijas, y las operaciones pendientes se
conservan en el dispositivo hasta poder enviarse.

**No se sincronizan** (quedan solo en cada dispositivo): categorías de
notas y su orden, estado completado/pendiente, recurrencia, coordenadas
geográficas de la ubicación, referencia al evento de origen al importar
del calendario del sistema, alarmas personales y preferencias de
apariencia. Al recibir una nota de otro usuario, esos campos locales se
conservan si ya existían en tu copia.

El registro y el inicio de sesión están abiertos temporalmente sin códigos de acceso ni puntos. Los vídeos recompensados son opcionales y permiten seguir acumulando puntos. Compartir calendarios requiere los permisos correspondientes.

## 4. Publicidad y consentimiento (UMP)

La aplicación integra **Google Mobile Ads (AdMob)**. Google y sus
socios pueden procesar identificadores del dispositivo (como el
identificador publicitario), información técnica del dispositivo y
datos de interacción con los anuncios, conforme a la política de
Google.

Antes de mostrar anuncios se solicita el consentimiento mediante el
marco de consentimiento de Google (UMP, IAB Europe):

- Si aceptas anuncios personalizados, los anuncios pueden personalizarse.
- Si rechazas o no aceptas, solo se sirven anuncios limitados/no
  personalizados (la propia plataforma de consentimiento así lo
  permite) y los vídeos de recompensas quedan desactivados.
- Puedes cambiar tu elección en cualquier momento desde
  **Ajustes → Opciones de privacidad**.

Además, la app inicializa opcionalmente **Firebase Core** (Google) para
funciones de mensajería; no se usa Firebase para cuentas ni datos de
calendario. La pantalla de desarrollo puede solicitar el identificador
de instalación de Firebase únicamente bajo demanda.

## 5. Finalidades y bases jurídicas

- Datos locales: prestar las funciones solicitadas por el usuario.
- Cuenta y sincronización opcional: ejecutar la cuenta y el calendario
  compartido solicitados por el usuario.
- Seguridad y prevención de abuso: interés legítimo y obligaciones
  aplicables.
- Publicidad: consentimiento cuando sea legalmente necesario y las
  demás bases aplicables al servicio publicitario.
- Consultas de tiempo, festivos, mapas y búsqueda de ubicaciones:
  ejecutar la función solicitada por el usuario en cada momento.

## 6. Proveedores y destinatarios

- **Supabase**: autenticación, base de datos y tiempo real para la
  sincronización opcional (proyecto en región europea; **[PENDIENTE DE
  COMPLETAR POR EL PROPIETARIO: denominación exacta del encargado y
  región contractual si se declara]**).
- **Google** (AdMob/UMP y, opcionalmente, Firebase Core): publicidad y
  consentimiento; mensajería solo si se activa.
- **Open-Meteo**: pronóstico meteorológico.
- **OpenStreetMap / Nominatim**: búsqueda de direcciones y teselas de mapa.
- **Nager.Date**: datos públicos de festivos.

No se venden datos personales. Los datos compartidos solo son accesibles
a los miembros autorizados de tu grupo conforme a las reglas de acceso
del backend (RLS: cada usuario solo puede acceder a sus calendarios).

## 7. Conservación y eliminación

- Datos locales: permanecen en el dispositivo hasta que los borres,
  elimines los datos de la aplicación o la desinstales. Desinstalar
  puede eliminar los datos locales no respaldados.
- Datos compartidos: permanecen mientras exista el grupo y sus
  registros. El propietario puede eliminar el grupo; un miembro puede
  salir de él.
- Cuenta: la app permite **cerrar sesión**, pero no incluye un borrado
  automático de la cuenta del servidor. Para eliminar tu cuenta y los
  datos asociados en Supabase, escribe a **ajatsoft@gmail.com** y se
  tramitará la solicitud. Cerrar sesión no borra por sí solo los datos
  ya sincronizados ni tus datos locales.
- Copias exportadas (backup, .ics, PDF): bórralas tú de los destinos
  donde las hayas guardado.
- **[PENDIENTE DE COMPLETAR POR EL PROPIETARIO: plazos concretos de
  conservación de registros técnicos de los proveedores, si no se
  limitan a lo indicado arriba.]**

## 8. Seguridad

Se aplican controles de acceso por usuario y pertenencia al grupo (RLS
en Supabase) y los códigos anteriores se guardan como hashes. Ningún
sistema conectado a Internet puede garantizar seguridad absoluta; el
usuario debe proteger sus credenciales y códigos de invitación.

## 9. Derechos de protección de datos

Las personas usuarias pueden solicitar acceso, rectificación,
supresión, limitación, oposición y portabilidad cuando proceda,
escribiendo a ajatsoft@gmail.com. También pueden presentar una
reclamación ante la Agencia Española de Protección de Datos (AEPD).
Como alternativa a la solicitud por correo, los datos locales pueden
borrarse en cualquier momento desde el propio dispositivo.

## 10. Menores

La aplicación no está diseñada para que menores creen cuentas o
compartan datos sin la autorización y supervisión que exija la
legislación aplicable.

## 11. Permisos de Android

La app de Android declara, entre otros: Internet (servicios en línea y
sincronización), notificaciones y alarmas exactas (recordatorios),
vibración, arranque tras reiniciar (avisos programados) y
lectura/escritura del **calendario del sistema** (solo se usan si
concedes el permiso al importar/exportar con el calendario del
teléfono; la app no pide permiso de ubicación GPS).

## 12. Cambios

Esta política podrá actualizarse si cambian las funciones, proveedores o
requisitos legales. La versión vigente se publicará junto a la
aplicación y dentro de la propia app (Ajustes → Política de privacidad).
