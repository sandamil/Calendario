import '../../../../config/theme/calendar_surfaces.dart';
import '../../../components/calendar_cards.dart';
import 'password_reset.dart';

import 'package:url_launcher/url_launcher.dart';

import 'account_view.dart';
import 'spaces_view.dart';
import '../../../data/local/task_database.dart';

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../config/supabase_config.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../data/local/calendar_database.dart';
import '../../../controllers/ads_service.dart';
import '../services/account_access_gate.dart';
import '../services/supabase_sync_service.dart';
import '../services/sync_merge_engine.dart';

class SyncView extends StatefulWidget {
  const SyncView({
    super.key,
    this.initialRegisterMode = false,
    this.requireRewards = AccountAccessGate.requireRewards,
  });

  /// Si es true, la pantalla se abre directamente en «Crear cuenta».
  final bool initialRegisterMode;
  final bool requireRewards;
  @override
  State<SyncView> createState() => _SyncViewState();
}

class _SyncViewState extends State<SyncView> {
  SupabaseSyncService? _service;
  Stream<User?>? _authStream;
  StreamSubscription<User?>? _authSubscription;
  Future<SharedCalendarInfo?>? _groupFuture;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _inviteCode = TextEditingController();
  final _accessCode = TextEditingController();
  bool _accessUnlocked = false;
  bool _checkingAccess = true;
  List<String> _calendarNames = [];
  String? _selectedCalendar;
  String? _inviteCodeToShare;
  String? _message;
  bool _registerMode = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _registerMode = widget.initialRegisterMode;
    if (widget.requireRewards) unawaited(_loadAccessGate());
    if (supabaseInitialized) {
      _service = SupabaseSyncService.instance;
      // Cachear el stream: authStateChanges crea uno nuevo en cada acceso y
      // el StreamBuilder se reiniciaría (y desmontaría el campo con foco)
      // en cada rebuild, p. ej. al abrir el teclado.
      _authStream = _service!.authStateChanges;
      _authSubscription = _authStream!.listen((user) {
        if (!mounted) return;
        setState(() {
          _groupFuture = user == null
              ? Future.value(null)
              : _service!.currentGroup();
          if (user != null) {
            unawaited(_service!.startIfLinked());
          }
          _message = null;
          _inviteCodeToShare = null;
        });
      });
    }
    _loadCalendarNames();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _email.dispose();
    _password.dispose();
    _inviteCode.dispose();
    _accessCode.dispose();
    super.dispose();
  }

  Future<void> _loadAccessGate() async {
    final unlocked = await AccountAccessGate.isUnlocked();
    await CalendarioAds.refreshPersonalizedAdsConsent();
    if (!mounted) return;
    setState(() {
      _accessUnlocked = unlocked;
      _checkingAccess = false;
    });
  }

  Future<void> _unlockAccess() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final unlocked = await AccountAccessGate.unlock(_accessCode.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _accessUnlocked = unlocked;
      _message = unlocked
          ? 'Acceso activado en este dispositivo.'
          : kIsWeb
          ? 'Código no válido. Revísalo o solicita otro al administrador.'
          : 'Código no válido. Comprueba que lo has copiado completo o consigue uno nuevo con recompensas.';
    });
  }

  Widget _lockedAccessPanel(ThemeData theme) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Icon(Icons.lock_outline, size: 48),
      const SizedBox(height: 12),
      Text(
        'Acceso con cuenta no activado',
        style: theme.textTheme.headlineSmall,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 8),
      Text(
        kIsWeb
            ? 'Para iniciar sesión o crear una cuenta en la web, pide un código '
                  'de acceso al administrador de Calendario.'
            : 'Para iniciar sesión o crear una cuenta necesitas un código de acceso. '
                  'Consíguelo completando recompensas (vídeos) en la pantalla de Recompensas '
                  'o pide un código al administrador de la app. '
                  'El acceso ganado con recompensas dura 1 mes y se renueva ganando otros '
                  '${AccountAccessGate.requiredRewardPoints} puntos dentro de ese periodo.',
        textAlign: TextAlign.center,
      ),
      if (!kIsWeb && !CalendarioAds.hasPersonalizedAdsConsent) ...[
        const SizedBox(height: 12),
        const Text(
          'Aviso: para acceder a los vídeos de recompensas —y con ello al registro— el consentimiento de anuncios tiene que estar activado (ON). Si está en «No», puede que no se sirvan vídeos; cámbialo en Opciones de privacidad (Ajustes o Recompensas).',
          textAlign: TextAlign.center,
        ),
      ],
      const SizedBox(height: 20),
      TextField(
        controller: _accessCode,
        autofillHints: const [AutofillHints.oneTimeCode],
        decoration: const InputDecoration(
          labelText: 'Código de acceso',
          prefixIcon: Icon(Icons.vpn_key_outlined),
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _busy ? null : _unlockAccess,
        icon: const Icon(Icons.lock_open_outlined),
        label: const Text('Desbloquear acceso'),
      ),
      if (!kIsWeb) ...[
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => context.push('/recompensas'),
          icon: const Icon(Icons.stars_rounded),
          label: const Text('Ganar puntos en Recompensas'),
        ),
      ],
      _messagePanel(theme),
    ],
  );

  Future<void> _loadCalendarNames() async {
    try {
      final rows = await CalendarioDB.db.getCuadranteList();
      final names =
          rows
              .map((row) => row.cuadranteName?.trim() ?? '')
              .where((name) => name.isNotEmpty)
              .toSet()
              .toList()
            ..sort();
      if (mounted) {
        setState(() {
          _calendarNames = names;
          _selectedCalendar ??= names.isEmpty ? null : names.first;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _message = 'No se pudieron leer los cuadrantes: $error');
      }
    }
  }

  Future<void> _authenticate() async {
    final minimum = _registerMode ? newPasswordMinimum : 6;
    if (_email.text.trim().isEmpty || _password.text.length < minimum) {
      setState(
        () => _message =
            'Introduce un correo y una contraseña de al menos $minimum caracteres.',
      );
      return;
    }
    await _run(() async {
      if (_registerMode) {
        final authenticated = await _service!.register(
          _email.text,
          _password.text,
        );
        _message = authenticated
            ? 'Cuenta creada. Ya puedes vincular un calendario.'
            : 'Cuenta creada. Revisa tu correo y confirma la dirección antes de iniciar sesión.';
      } else {
        await _service!.signIn(_email.text, _password.text);
        _message = 'Sesión iniciada.';
      }
    });
  }

  Future<void> _resetPassword() async {
    await _run(() async {
      final opened = await launchUrl(
        Uri.parse(recoveryAddress),
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      _message = opened
          ? 'Solicita el enlace en el navegador y abre el correo en ese mismo navegador.'
          : 'Abre $recoveryAddress en tu navegador.';
    });
  }

  Future<Set<String>?> _chooseNotes([String? group]) async {
    final notes = await NotasDB.instance.getNotesFromDB();
    final selected = group == null
        ? <String>{}
        : await _service!.selectedNotes(group);
    if (!mounted) return null;
    return showDialog<Set<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text('Compartir notas (${selected.length})'),
          content: SizedBox(
            width: 400,
            height: 360,
            child: ListView(
              children: [
                const Text(
                  'Solo se enviarán las notas marcadas, con su contenido y ubicación. Las nuevas quedan privadas. Desmarcar detiene futuros envíos y conserva las copias ya compartidas.',
                ),
                if (notes.isEmpty) const Text('No tienes notas locales.'),
                for (final note in notes)
                  if (note.syncKey != null)
                    CheckboxListTile(
                      title: Text(note.title ?? 'Nota'),
                      subtitle: Text(
                        note.systemCalendarId == null
                            ? 'Local'
                            : 'Importada del teléfono',
                      ),
                      value: selected.contains(note.syncKey),
                      onChanged: (v) => update(() {
                        if (v == true) {
                          selected.add(note.syncKey!);
                        } else {
                          selected.remove(note.syncKey);
                        }
                      }),
                    ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createGroup() async {
    final name = _selectedCalendar;
    if (name == null) {
      setState(() => _message = 'No hay cuadrantes guardados para compartir.');
      return;
    }
    await _run(() async {
      final keys = await _chooseNotes();
      if (keys == null) return;
      final info = await _service!.createSharedCalendar(name, notes: keys);
      _inviteCodeToShare = info.inviteCode;
      _groupFuture = _service!.currentGroup();
      final result = await _service!.sync();
      _message =
          'Calendario compartido creado. Operaciones enviadas: ${result.updatedInCloud}';
    });
  }

  Future<void> _joinGroup() async {
    await _run(() async {
      final keys = await _chooseNotes();
      if (keys == null) return;
      final info = await _service!.joinSharedCalendar(
        _inviteCode.text,
        notes: keys,
      );
      _groupFuture = _service!.currentGroup();
      final result = await _service!.sync();
      _message = result.conflicts.isEmpty
          ? 'Vinculado a "${info.calendarName}". Sincronización completada.'
          : 'Vinculado. Hay ${result.conflicts.length} conflictos que necesitan decisión.';
    });
  }

  Future<void> _runSync() async {
    await _run(() async {
      var result = await _service!.sync(forcePull: true);
      if (result.conflicts.isNotEmpty && mounted) {
        final choices = <String, SyncConflictResolution>{};
        for (final key in result.conflicts) {
          if (!mounted) return;
          final value = await showDialog<SyncConflictResolution>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Cambios simultáneos'),
              scrollable: true,
              content: Text(result.details[key] ?? 'Revisar este cambio'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Decidir más tarde'),
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.pop(ctx, SyncConflictResolution.keepThisDevice),
                  child: const Text('Conservar este móvil'),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.pop(ctx, SyncConflictResolution.useSharedCopy),
                  child: const Text('Usar el compartido'),
                ),
              ],
            ),
          );
          if (value != null) choices[key] = value;
        }
        if (choices.isNotEmpty) {
          result = await _service!.sync(forcePull: true, choices: choices);
        }
      }
      _message = result.conflicts.isEmpty
          ? 'Sincronización terminada. Cambios locales: ${result.updatedOnDevice}; operaciones en nube: ${result.updatedInCloud}.'
          : 'Quedan ${result.conflicts.length} conflictos sin resolver.';
      await _loadCalendarNames();
    });
  }

  Future<void> _regenerateInviteCode() async {
    await _run(() async {
      _inviteCodeToShare = await _service!.regenerateInviteCode();
      _message =
          'Se ha generado un código nuevo. El anterior deja de funcionar.';
    });
  }

  Future<void> _leaveGroup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Desvincular calendario'),
        content: const Text(
          'Se eliminará la vinculación. Si eres el propietario, también se borrará el calendario compartido de la nube. Los datos locales de este móvil no se borrarán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(() async {
      await _service!.leaveGroup();
      _groupFuture = Future.value(null);
      _message = 'Calendario desvinculado. Los datos locales se conservan.';
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await action();
    } catch (error) {
      _message = _friendlyError(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object error) {
    final text = error.toString().toLowerCase();
    if (text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('clientexception')) {
      return 'Sin conexión: no se pudo contactar el servidor. '
          'Comprueba tu conexión a internet (Wi-Fi/datos y DNS) e inténtalo de nuevo.';
    }
    if (error is AuthException) {
      final message = error.message.toLowerCase();
      if (message.contains('already registered') ||
          message.contains('already been registered')) {
        return 'Ese correo ya tiene una cuenta.';
      }
      if (message.contains('invalid login credentials')) {
        return 'Correo o contraseña incorrectos.';
      }
      if (message.contains('email not confirmed')) {
        return 'Confirma tu correo antes de iniciar sesión.';
      }
      if (message.contains('password')) {
        return 'Comprueba la contraseña; usa al menos 8 caracteres para una nueva.';
      }
      return error.message;
    }
    if (error is PostgrestException) {
      return 'No se pudo completar la operación en la base de datos: ${error.message}';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _account(User user) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: CalendarSurfaces.panel(
        Theme.of(context).brightness == Brightness.dark,
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CalendarMark(Icons.account_circle_outlined),
                title: const Text('Sesión iniciada'),
                subtitle: SelectableText(user.email ?? user.id),
              ),
              const Divider(),
              ListTile(
                leading: const CalendarMark(Icons.manage_accounts_outlined),
                title: const Text('Ver mi cuenta'),
                subtitle: const Text('Identificador y calendarios vinculados'),
                onTap: () => Navigator.pop(ctx, 'account'),
              ),
              ListTile(
                leading: CalendarMark(
                  Icons.logout_rounded,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: Text(
                  'Cerrar sesión',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                onTap: () => Navigator.pop(ctx, 'out'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || _service?.currentUser?.id != user.id) {
      return;
    }
    if (choice == 'account') {
      context.push('/cuenta');
      return;
    }
    final confirmed = await confirmSignOut(context, user);
    if (!mounted || confirmed != true || _service?.currentUser?.id != user.id) {
      return;
    }
    try {
      await _service!.signOut();
      if (mounted) {
        _password.clear();
        _email.clear();
        _inviteCode.clear();
        setState(() => _registerMode = false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_friendlyError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bg = CalendarSurfaces.background(dark);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        centerTitle: true,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Volver al menú',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/menu'),
        ),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Mis calendarios',
            style: CalendarSurfaces.title(theme.colorScheme.onSurface),
          ),
        ),
        actions: [
          if (_supabaseReady)
            StreamBuilder<User?>(
              stream: _authStream,
              builder: (context, snapshot) {
                final user = _service!.currentUser;
                if (user == null) return const SizedBox.shrink();
                return IconButton(
                  tooltip: 'Mi cuenta · ${user.email ?? "Sesión iniciada"}',
                  icon: Icon(
                    Icons.account_circle_outlined,
                    color: CalendarSurfaces.accent(dark),
                    size: 28,
                  ),
                  onPressed: _busy ? null : () => _account(user),
                );
              },
            ),
        ],
      ),
      body: !_supabaseReady
          ? _supabaseUnavailable()
          : StreamBuilder<User?>(
              stream: _authStream,
              builder: (context, snapshot) {
                final user = snapshot.data ?? _service!.currentUser;
                if (snapshot.connectionState == ConnectionState.waiting &&
                    user == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (user != null) {
                  return SpacesView(
                    _sharedPanel(theme),
                    key: ValueKey(user.id),
                  );
                }
                if (!widget.requireRewards) return _authenticationPanel(theme);
                if (_checkingAccess) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _accessUnlocked
                    ? _authenticationPanel(theme)
                    : _lockedAccessPanel(theme);
              },
            ),
    );
  }

  bool get _supabaseReady => _service != null && supabaseInitialized;

  Widget _supabaseUnavailable() => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 48),
          SizedBox(height: 12),
          Text(
            'Servicios en la nube no disponibles',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'La aplicación sigue funcionando en modo local. No se ha podido inicializar Supabase en este dispositivo.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );

  Widget _authenticationPanel(ThemeData theme) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: CalendarCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.cloud_sync_rounded, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    _registerMode ? 'Crear cuenta' : 'Iniciar sesión',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Usa la misma cuenta en tus dispositivos para gestionar tus calendarios compartidos.',
                    textAlign: TextAlign.center,
                  ),
                  if (_registerMode && !widget.requireRewards)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Registro abierto. No necesitas puntos ni código de acceso.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: _registerMode
                          ? 'Contraseña (mínimo 8 caracteres)'
                          : 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _busy ? null : _authenticate,
                    icon: Icon(
                      _registerMode ? Icons.person_add_alt_1 : Icons.login,
                    ),
                    label: Text(_registerMode ? 'Crear cuenta' : 'Entrar'),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _registerMode = !_registerMode;
                            _message = null;
                          }),
                    child: Text(
                      _registerMode
                          ? 'Ya tengo cuenta: iniciar sesión'
                          : 'Crear una cuenta nueva',
                    ),
                  ),
                  if (!_registerMode)
                    TextButton(
                      onPressed: _busy ? null : _resetPassword,
                      child: const Text('He olvidado mi contraseña'),
                    ),
                  _messagePanel(theme),
                  if (_busy)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _sharedPanel(ThemeData theme) => FutureBuilder<SharedCalendarInfo?>(
    future: _groupFuture ??= _service!.currentGroup(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      final group = snapshot.data;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (group == null) ...[
            Text(
              'Crear calendario compartido',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            const Text(
              'Elige un cuadrante existente. Se compartirán sus turnos y las notas que selecciones. Las alarmas programadas seguirán siendo propias de cada dispositivo.',
            ),
            const SizedBox(height: 12),
            if (_calendarNames.isEmpty)
              const Text('Primero crea un cuadrante y asígnale algunos turnos.')
            else
              DropdownButtonFormField<String>(
                initialValue: _selectedCalendar,
                decoration: const InputDecoration(
                  labelText: 'Cuadrante',
                  border: OutlineInputBorder(),
                ),
                items: _calendarNames
                    .map(
                      (name) =>
                          DropdownMenuItem(value: name, child: Text(name)),
                    )
                    .toList(),
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _selectedCalendar = value),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy || _calendarNames.isEmpty ? null : _createGroup,
              icon: const Icon(Icons.add_link_rounded),
              label: const Text('Crear y compartir'),
            ),
            const SizedBox(height: 24),
            Text('Unirse con código', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _inviteCode,
              textCapitalization: TextCapitalization.characters,
              maxLength: 12,
              decoration: const InputDecoration(
                labelText: 'Código de invitación',
                border: OutlineInputBorder(),
              ),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _joinGroup,
              icon: const Icon(Icons.group_add_rounded),
              label: const Text('Unirme al calendario'),
            ),
          ] else ...[
            Text('Calendario compartido', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.calendar_month_rounded),
                title: Text(group.calendarName),
                subtitle: Text(
                  '${group.memberCount} miembro(s) · ${group.isOwner ? 'Propietario' : 'Miembro'}',
                ),
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.checklist),
              label: const Text('Elegir notas que se envían'),
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      final keys = await _chooseNotes(group.id);
                      if (keys != null) {
                        await _service!.selectNotes(group.id, keys);
                      }
                    }),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _runSync,
              icon: const Icon(Icons.sync_rounded),
              label: const Text('Sincronizar ahora'),
            ),
            if (group.isOwner)
              TextButton.icon(
                onPressed: _busy ? null : _regenerateInviteCode,
                icon: const Icon(Icons.key_rounded),
                label: const Text('Generar código de invitación'),
              ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _leaveGroup,
              icon: const Icon(Icons.link_off_rounded),
              label: Text(
                group.isOwner ? 'Eliminar grupo compartido' : 'Salir del grupo',
              ),
            ),
            if (_inviteCodeToShare != null) ...[
              const SizedBox(height: 14),
              const Text('Código para invitar a otra persona'),
              SelectableText(
                _inviteCodeToShare!,
                style: theme.textTheme.headlineSmall,
              ),
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: _inviteCodeToShare!),
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Código copiado')),
                  );
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('Copiar código'),
              ),
            ],
          ],
          _messagePanel(theme),
          if (_busy)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            ),
          const SizedBox(height: 12),
          const Text(
            'Los turnos y las notas se guardan primero en este dispositivo. Solo se envían los registros modificados; los cambios recibidos se aplican automáticamente mientras la conexión esté activa.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      );
    },
  );

  Widget _messagePanel(ThemeData theme) {
    if (_message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        _message!,
        style: TextStyle(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
