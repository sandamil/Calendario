import 'package:calendario2/app/components/calendar_page.dart';

import '../services/spaces.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../config/supabase_config.dart';
import '../providers/auth_provider.dart';
import '../services/supabase_sync_service.dart';

/// Datos de la cuenta (sesión de Supabase) y estado del calendario
/// compartido vinculado. Se abre desde Ajustes o Mis calendarios.
class AccountView extends ConsumerStatefulWidget {
  const AccountView({super.key});

  @override
  ConsumerState<AccountView> createState() => _AccountViewState();
}

class _AccountViewState extends ConsumerState<AccountView> {
  bool _busy = false;
  String? _message;

  Future<void> _signOut(User user) async {
    final confirmed = await confirmSignOut(context, user);
    if (!mounted ||
        confirmed != true ||
        SupabaseSyncService.instance.currentUser?.id != user.id) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await SupabaseSyncService.instance.signOut();
      if (!mounted) return;
      context.go('/ajustes');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'No se pudo cerrar sesión: $error';
      });
    }
  }

  String _memberSince(String? createdAt) {
    final parsed = createdAt == null ? null : DateTime.tryParse(createdAt);
    if (parsed == null) return createdAt ?? '—';
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Volver',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/ajustes'),
          ),
          title: const Text('Cuenta'),
        ),
        body: SafeArea(
          child: !supabaseInitialized
              ? _unavailablePanel()
              : ref
                    .watch(authUserProvider)
                    .when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, _) => _messagePanel(
                        theme,
                        'No se pudo cargar la cuenta: $error',
                      ),
                      data: (user) => user == null
                          ? _loggedOutPanel(theme)
                          : _accountPanel(theme, user),
                    ),
        ),
      ),
    );
  }

  Widget _unavailablePanel() => const Center(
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

  Widget _loggedOutPanel(ThemeData theme) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Icon(Icons.lock_outline, size: 48),
      const SizedBox(height: 12),
      Text(
        'No has iniciado sesión',
        style: theme.textTheme.headlineSmall,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 8),
      const Text(
        'Inicia sesión o crea una cuenta para compartir tu calendario y tus notas con otras personas.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: () => context.push('/sincronizacion'),
        icon: const Icon(Icons.login),
        label: const Text('Ir a iniciar sesión'),
      ),
    ],
  );

  Widget _accountPanel(ThemeData theme, User user) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      CalendarCard(
        child: Column(
          children: [
            ListTile(
              leading: const CalendarMark(Icons.email_outlined),
              title: const Text('Correo electrónico'),
              subtitle: SelectableText(user.email ?? '—'),
            ),
            ListTile(
              leading: const CalendarMark(Icons.badge_outlined),
              title: const Text('ID de usuario'),
              subtitle: SelectableText(user.id),
            ),
            ListTile(
              leading: const CalendarMark(Icons.calendar_today_outlined),
              title: const Text('Miembro desde'),
              subtitle: Text(_memberSince(user.createdAt)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Consumer(
        builder: (ctx, ref, _) {
          final s = ref.watch(activeSpacesProvider);
          if (s == null) return const SizedBox.shrink();
          return CalendarCard(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Calendarios vinculados'),
                  trailing: Text('${s.calendars.length}'),
                ),
                for (final c in s.calendars)
                  ListTile(
                    leading: CalendarMark(
                      Icons.calendar_month_outlined,
                      color: tint(c),
                    ),
                    title: Text(c['name']),
                    subtitle: Text(levels[c['level']]),
                  ),
              ],
            ),
          );
        },
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: _busy ? null : () => context.push('/sincronizacion'),
        icon: const Icon(Icons.sync),
        label: const Text('Gestionar sincronización'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: _busy ? null : () => _signOut(user),
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.logout),
        label: const Text('Cerrar sesión'),
      ),
      if (_message != null) ...[
        const SizedBox(height: 16),
        _messagePanel(theme, _message!),
      ],
    ],
  );

  Widget _messagePanel(ThemeData theme, String message) => Card(
    color: theme.colorScheme.errorContainer,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Text(message, style: theme.textTheme.bodyMedium),
    ),
  );
}

Future<bool?> confirmSignOut(
  BuildContext context,
  User user,
) => showDialog<bool>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: const Text('¿Cerrar sesión?'),
    content: Text(
      'Saldrás de ${user.email ?? "esta cuenta"}. Los datos locales seguirán en este dispositivo.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(ctx, false),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(ctx, true),
        child: const Text('Cerrar sesión'),
      ),
    ],
  ),
);
