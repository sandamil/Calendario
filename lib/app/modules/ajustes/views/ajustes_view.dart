import '../../../components/calendar_cards.dart';
import '../../../../config/theme/calendar_surfaces.dart';
import '../../migration/wizard.dart';

import 'package:calendario2/config/supabase_config.dart';

import 'storage_stub.dart' if (dart.library.js_interop) 'storage_web.dart';

import 'package:flutter/foundation.dart';
import 'package:calendario2/app/controllers/ads_provider.dart';

import 'package:calendario2/app/controllers/ads_service.dart';
import 'package:calendario2/app/modules/ajustes/providers/ajustes_provider.dart';
import 'package:calendario2/app/modules/sync/providers/auth_provider.dart';
import 'package:calendario2/config/theme/theme_provider.dart';
import 'package:calendario2/config/util/app_link.dart';
import 'package:material_ui/material_ui.dart';
import 'package:calendario2/config/translations/localization_service.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AjustesView extends ConsumerWidget {
  const AjustesView({super.key});

  Future<bool> _goHome(BuildContext context, WidgetRef ref) async {
    ref.read(adsProvider.notifier).ensureHomeBanner();
    context.go('/home');
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(ajustesProvider);
    final currentUser = ref.watch(authUserProvider).asData?.value;
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final notifier = ref.read(ajustesProvider.notifier);

    final locale = Localizations.localeOf(context);
    String tr(String label) => LocalizationService.translate(label, locale);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    final background = CalendarSurfaces.background(dark);
    final accent = CalendarSurfaces.accent(dark);
    final motion = CalendarSurfaces.motion(context);
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    Widget link(
      IconData icon,
      String name,
      VoidCallback open, {
      String? detail,
      bool external = false,
    }) => CalendarPress(
      child: ListTile(
        leading: CalendarMark(icon),
        title: Text(tr(name)),
        subtitle: detail == null ? null : Text(detail),
        trailing: Icon(
          external ? Icons.open_in_new_rounded : Icons.chevron_right_rounded,
          size: 20,
          color: ink.withValues(alpha: .5),
        ),
        onTap: open,
      ),
    );
    int sectionIndex = 0;
    Widget section(String name, List<Widget> items) {
      final group = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 10, 6, 8),
            child: Text(
              tr(name),
              style: CalendarSurfaces.title(ink.withValues(alpha: .74), 15),
            ),
          ),
          CalendarCard(
            child: Column(
              children: [
                for (final (index, item) in items.indexed) ...[
                  if (index > 0) CalendarSurfaces.divider(ink),
                  item,
                ],
              ],
            ),
          ),
        ],
      );
      if (motion == Duration.zero) return group;
      return TweenAnimationBuilder<double>(
        duration:
            motion + Duration(milliseconds: 25 * (sectionIndex++).clamp(0, 4)),
        curve: Curves.easeOutCubic,
        tween: Tween(begin: 0, end: 1),
        builder: (_, v, child) => Transform.translate(
          offset: Offset(0, 10 * (1 - v)),
          child: Opacity(opacity: v, child: child),
        ),
        child: group,
      );
    }

    return PopScope(
      canPop: !android,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && android) _goHome(context, ref);
      },
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          scrolledUnderElevation: 0,
          centerTitle: true,
          leading: IconButton(
            tooltip: tr('Inicio'),
            icon: const Icon(Icons.home_outlined),
            onPressed: () => _goHome(context, ref),
          ),
          title: Text(tr('Ajustes'), style: CalendarSurfaces.title(ink)),
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: SingleChildScrollView(
                primary: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    section('General', [
                      SwitchListTile(
                        secondary: AnimatedSwitcher(
                          duration: motion,
                          child: CalendarMark(
                            isDark
                                ? Icons.dark_mode_outlined
                                : Icons.light_mode_outlined,
                            key: ValueKey(isDark),
                          ),
                        ),
                        title: Text(tr('Tema')),
                        subtitle: Text(tr(isDark ? 'Oscuro' : 'Claro')),
                        activeThumbColor: accent,
                        value: isDark,
                        onChanged: notifier.changeTheme,
                      ),
                      link(
                        Icons.translate_rounded,
                        'Idioma',
                        () => context.push('/idioma'),
                        detail: settings.selectedLanguage.name,
                      ),
                    ]),
                    section('Cuenta', [
                      if (currentUser != null) ...[
                        link(
                          Icons.account_circle_outlined,
                          'Cuenta',
                          () => context.push('/cuenta'),
                          detail: currentUser.email,
                        ),
                        link(
                          Icons.people_outline,
                          'Mis calendarios',
                          () => context.push('/sincronizacion'),
                        ),
                      ] else ...[
                        link(
                          Icons.login_rounded,
                          'Login',
                          () => context.push('/sincronizacion'),
                        ),
                        link(
                          Icons.person_add_alt_1,
                          'Registro',
                          () => context.push('/sincronizacion?mode=register'),
                        ),
                      ],
                    ]),
                    section('Calendario', [
                      link(
                        Icons.category_outlined,
                        'Categorías',
                        () => context.push('/categorias'),
                      ),
                      link(
                        Icons.event_outlined,
                        'Festivos',
                        () => context.push('/festivos'),
                      ),
                      link(
                        Icons.cake_outlined,
                        'Eventos y cumpleaños',
                        () => context.push('/eventos'),
                      ),
                      link(
                        Icons.wb_sunny_outlined,
                        'El tiempo',
                        () => context.push('/tiempo'),
                      ),
                      if (android)
                        link(
                          Icons.calendar_month_outlined,
                          'Calendario del sistema',
                          () => context.push('/calendario-sistema'),
                        ),
                    ]),
                    section('Datos y copias', [
                      link(
                        Icons.backup_outlined,
                        'Backup',
                        () => context.push('/backup'),
                        detail: tr('Guardar o restaurar una copia'),
                      ),
                      link(
                        Icons.import_export,
                        'Migrar desde Google Calendar',
                        () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const MigrationWizard(),
                          ),
                        ),
                      ),
                      link(
                        Icons.picture_as_pdf_outlined,
                        'Exportar Pdf',
                        () => context.push('/informes'),
                      ),
                    ]),
                    section('Avisos', [
                      if (kIsWeb &&
                          _pushEndpoint.isNotEmpty &&
                          _vapid.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.all(14),
                          child: _PushTile(),
                        ),
                      ListTile(
                        leading: const CalendarMark(Icons.alarm_outlined),
                        title: Text(tr('Ajustes alarma')),
                        subtitle: Text(tr('Pronto Disponible')),
                        enabled: false,
                      ),
                    ]),
                    section('Sobre Nosotros', [
                      link(
                        Icons.info_outline,
                        'Información App',
                        () => context.push('/about'),
                      ),
                      link(
                        Icons.policy_outlined,
                        'Política de privacidad',
                        () => context.push('/privacy-policy'),
                      ),
                      if (android)
                        link(
                          Icons.privacy_tip_outlined,
                          'Opciones de privacidad',
                          () => CalendarioAds.showPrivacyOptions(),
                        ),
                      link(
                        Icons.star_outline_rounded,
                        'Valora esta app',
                        AppLink.openStoreReview,
                        external: true,
                      ),
                    ]),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _pushEndpoint = plannerEndpoint;
const _vapid = plannerPublicKey;

class _PushTile extends StatefulWidget {
  const _PushTile();
  @override
  State<_PushTile> createState() => _PushTileState();
}

class _PushTileState extends State<_PushTile> {
  String status = 'loading';
  @override
  void initState() {
    super.initState();
    change('status');
  }

  Future<void> change(String action) async {
    if (action != 'status') setState(() => status = 'loading');
    final result = await pushAction(action, _pushEndpoint, _vapid);
    if (mounted) setState(() => status = result);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Avisos de Calendario en este dispositivo',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      Text(switch (status) {
        'loading' => 'Comprobando…',
        'login' => 'Inicia sesión en Mis calendarios para recibir avisos.',
        'unsupported' => 'En iPhone abre la app instalada en la pantalla de inicio. Este navegador necesita admitir notificaciones.',
        'denied' => 'Permiso denegado. Revisa los permisos de notificaciones.',
        'error' =>
          'No se ha podido confirmar el estado. Comprueba la conexión.',
        'on' => 'Activados. Puedes desactivarlos para este dispositivo.',
        _ => 'Opcional. Enviaremos al servidor la suscripción del navegador para recibir avisos de cambios compartidos, permisos, intercambios y novedades. Programa recordatorios en Planificador → Avisos.',
      }),
      if (!['loading', 'unsupported', 'disabled', 'login'].contains(status))
        TextButton(
          onPressed: () => change(switch (status) {
            'on' => 'disable',
            'error' => 'status',
            _ => 'enable',
          }),
          child: Text(switch (status) {
            'on' => 'Desactivar',
            'error' => 'Comprobar',
            _ => 'Activar',
          }),
        ),
    ],
  );
}
