import 'package:calendario2/app/components/calendar_page.dart';
import 'package:material_ui/material_ui.dart';

/// Texto de la política de privacidad mostrada dentro de la app.
/// Debe mantenerse sincronizado con `privacy-policy.md` (raíz del repo),
/// que es la versión externa publicada. Ver docs/wiki-mantenimiento.md
/// para el criterio general de mantener documentación y código alineados.
class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  static const String privacyPolicyText =
      r'''POLÍTICA DE PRIVACIDAD DE CALENDARIO

Última actualización: 23 de diciembre de 2026.

[PENDIENTE DE COMPLETAR POR EL PROPIETARIO: identidad legal y domicilio del responsable; plazos de conservación de registros de proveedores si aplica; validación con asesoría especializada antes de distribuir.]

1. RESPONSABLE Y CONTACTO
Aplicación: Calendario (turnos, cuadrantes y notas). Desarrollador/marca: AJATSoft. Contacto de privacidad: ajatsoft@gmail.com. Responsable legal: pendiente de completar con el nombre o razón social y domicilio del titular.

2. USO LOCAL SIN CUENTA
Calendario puede utilizarse sin crear una cuenta. En ese modo, turnos, cuadrantes, notas, recordatorios y preferencias se guardan exclusivamente en el dispositivo y no se envían a ningún servidor mientras no actives la sincronización opcional. Algunas funciones en línea reciben solo la consulta necesaria: el tiempo (Open-Meteo) recibe las coordenadas de la ubicación elegida; los festivos (Nager.Date) es una consulta pública por país y año sin datos personales; la búsqueda de ubicaciones y el mapa (OpenStreetMap/Nominatim) reciben el texto buscado y descargan teselas del mapa; la publicidad se trata en la sección 4. Las copias de seguridad exportadas se guardan en el destino que elija el usuario.

3. CUENTA Y SINCRONIZACIÓN OPCIONAL (SUPABASE)
Si utilizas calendarios en línea o compartes un cuadrante, la aplicación utiliza Supabase (autenticación por correo, base de datos PostgreSQL con reglas de acceso por usuario/grupo y tiempo real). No se utiliza Firebase Authentication ni Cloud Firestore para la cuenta ni para los datos compartidos. Se transmiten y almacenan en Supabase, para tus calendarios en línea, incluidos los privados: correo e identificador interno de usuario; pertenencia al grupo (miembros y rol); nombre del calendario compartido; turnos (fecha, título, descripción, horas de inicio y fin, color y cuadrante); notas del calendario compartido (título, contenido, ubicación como texto, fechas, si es importante y modo de notificación); y el hash del código de invitación anterior. Se almacenan los nombres asignados a personas y grupos y sus permisos. Los códigos personales se guardan en una tabla privada, caducan en 48 horas y se invalidan al usarlos o sustituirlos. La primera cuenta que acepte el código queda vinculada. Los nuevos calendarios requieren conexión. Ocultarlos en la agenda no retira el acceso de terceros.
La sincronización anterior, una vez configurada, se reanuda automáticamente al abrir la app y sube los cambios con un breve retardo; las actualizaciones de otros dispositivos llegan en tiempo real. Ante conflictos no se sobreescribe a ciegas: se conserva la copia local o compartida según la resolución elegida y las operaciones pendientes se guardan en el dispositivo hasta poder enviarse.
No se sincronizan (quedan solo en cada dispositivo): categorías y su orden, estado completada/pendiente, recurrencia, coordenadas geográficas, referencia al evento de origen al importar del calendario del sistema, alarmas personales y preferencias de apariencia. Al recibir una nota de otro usuario, esos campos locales se conservan si ya existían en tu copia.
El registro y el inicio de sesión están abiertos temporalmente sin códigos de acceso ni puntos. Los vídeos recompensados son opcionales y permiten seguir acumulando puntos. Compartir calendarios requiere los permisos correspondientes.

4. PUBLICIDAD Y CONSENTIMIENTO (UMP)
La aplicación integra Google Mobile Ads (AdMob). Google y sus socios pueden procesar identificadores del dispositivo (como el identificador publicitario), información técnica y datos de interacción con los anuncios conforme a la política de Google. Antes de mostrar anuncios se solicita el consentimiento mediante el marco de Google (UMP/IAB): si aceptas anuncios personalizados, pueden personalizarse; si rechazas, solo se sirven anuncios limitados y los vídeos de recompensas quedan desactivados. Puedes cambiar tu elección en Ajustes → Opciones de privacidad. Además, la app inicializa opcionalmente Firebase Core (Google) para funciones de mensajería; no se usa Firebase para cuentas ni datos de calendario.

5. FINALIDADES Y BASES JURÍDICAS
- Datos locales: prestar las funciones solicitadas por el usuario.
- Cuenta y sincronización opcional: ejecutar la cuenta y el calendario compartido solicitados.
- Seguridad y prevención de abuso: interés legítimo y obligaciones aplicables.
- Publicidad: consentimiento cuando sea legalmente necesario y demás bases aplicables.
- Consultas de tiempo, festivos, mapas y búsqueda de ubicaciones: ejecutar la función solicitada en cada momento.

6. PROVEEDORES Y DESTINATARIOS
Supabase (sincronización opcional, proyecto en región europea); Google (AdMob/UMP y, opcionalmente, Firebase Core); Open-Meteo (tiempo); OpenStreetMap/Nominatim (búsqueda y mapa); Nager.Date (festivos). No se venden datos personales. Los datos compartidos solo son accesibles a los miembros autorizados de tu grupo conforme a las reglas de acceso del backend (RLS).

7. CONSERVACIÓN Y ELIMINACIÓN
- Datos locales: permanecen hasta que el usuario los borre, elimine los datos de la aplicación o la desinstale. Desinstalar puede eliminar los datos locales no respaldados.
- Datos compartidos: permanecen mientras exista el grupo y sus registros. El propietario puede eliminar el grupo; un miembro puede salir.
- Cuenta: la app permite cerrar sesión, pero no incluye borrado automático de la cuenta del servidor. Para eliminar tu cuenta y los datos asociados en Supabase, escribe a ajatsoft@gmail.com. Cerrar sesión no borra por sí solo los datos ya sincronizados ni tus datos locales.
- Copias exportadas (backup, .ics, PDF): el usuario debe borrar las copias guardadas fuera de la aplicación.

8. SEGURIDAD
Se aplican controles de acceso por usuario y pertenencia al grupo (RLS en Supabase) y los códigos de invitación anteriores se guardan como hashes. Ningún sistema conectado a Internet puede garantizar seguridad absoluta; el usuario debe proteger sus credenciales y códigos de invitación.

9. DERECHOS DE PROTECCIÓN DE DATOS
Cuando proceda, pueden solicitarse acceso, rectificación, supresión, limitación, oposición y portabilidad escribiendo a ajatsoft@gmail.com. También puede presentarse una reclamación ante la Agencia Española de Protección de Datos (AEPD). Los datos locales pueden borrarse en cualquier momento desde el propio dispositivo.

10. MENORES
La aplicación no está diseñada para que menores creen cuentas o compartan datos sin la autorización y supervisión exigidas por la legislación aplicable.

11. PERMISOS DE ANDROID
La app declara, entre otros: Internet; notificaciones y alarmas exactas (recordatorios); vibración; arranque tras reiniciar (avisos programados); y lectura/escritura del calendario del sistema solo si concedes ese permiso al importar/exportar. No pide permiso de ubicación GPS.

12. MODIFICACIONES
Esta política podrá actualizarse si cambian las funciones, proveedores o requisitos legales. La versión vigente se publicará junto a la aplicación y dentro de la propia app.
''';

  @override
  Widget build(BuildContext context) {
    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Política de privacidad'),
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Scrollbar(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: CalendarCard(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: SelectableText(
                        privacyPolicyText,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(height: 1.55),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
