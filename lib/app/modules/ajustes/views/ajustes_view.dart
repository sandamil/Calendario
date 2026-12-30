import '../../migration/wizard.dart';

import 'package:calendario2/config/supabase_config.dart';

import 'storage_stub.dart' if (dart.library.js_interop) 'storage_web.dart';

import 'package:flutter/foundation.dart';
import 'package:calendario2/app/controllers/ads_provider.dart';

import 'package:calendario2/app/components/custom_dialog.dart';
import 'package:calendario2/app/controllers/ads_service.dart';
import 'package:calendario2/app/modules/ajustes/providers/ajustes_provider.dart';
import 'package:calendario2/app/modules/sync/providers/auth_provider.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:calendario2/config/theme/theme_provider.dart';
import 'package:calendario2/config/theme/my_fonts.dart';
import 'package:calendario2/config/util/app_link.dart';
import 'package:calendario2/config/util/assets.dart';
import 'package:calendario2/widgets/setting_title.dart';
import 'package:calendario2/widgets/setting_title_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:calendario2/config/translations/localization_service.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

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

    return PopScope(
      canPop: !(!kIsWeb && defaultTargetPlatform == TargetPlatform.android),
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if ((!kIsWeb && defaultTargetPlatform == TargetPlatform.android)) {
          _goHome(context, ref);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: Icon(Icons.home, color: primaryColor, size: 26.sp),
            onPressed: () => _goHome(context, ref),
          ),
          centerTitle: false,
          elevation: 0,
          backgroundColor: Colors.transparent,
          title: Text(
            LocalizationService.translate(
              'Ajustes',
              Localizations.localeOf(context),
            ),
            style: CustomTextStyle.appBarTitle(context: context),
          ),
        ),
        body: Container(
          padding: EdgeInsets.symmetric(horizontal: 15.w),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (kIsWeb && _pushEndpoint.isNotEmpty && _vapid.isNotEmpty)
                  const _PushTile(),
                SettingTitleTile(
                  LocalizationService.translate(
                    'General',
                    Localizations.localeOf(context),
                  ),
                ),
                SettingTile(
                  icon: ConstrainedBox(
                    constraints: const BoxConstraints.expand(
                      height: 50,
                      width: 50,
                    ),
                    child: Icon(
                      isDark ? Icons.dark_mode : Icons.light_mode,
                      size: 32,
                    ),
                  ),
                  btnText: LocalizationService.translate(
                    'Tema',
                    Localizations.localeOf(context),
                  ),
                  trailing: GestureDetector(
                    onTap: notifier.cambioModo,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints.expand(
                        height: 40,
                        width: 80,
                      ),
                      child: Icon(
                        isDark ? Icons.toggle_on : Icons.toggle_off,
                        size: 40,
                      ),
                    ),
                  ),
                ),
                SettingTile(
                  icon: const Icon(Icons.backup, size: 20),
                  btnText: LocalizationService.translate(
                    'Backup',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () {
                    context.push('/backup');
                  },
                ),
                SettingTile(
                  icon: const Icon(Icons.wb_sunny_outlined, size: 20),
                  btnText: LocalizationService.translate(
                    'El tiempo',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => context.push('/tiempo'),
                ),
                SettingTile(
                  icon: const Icon(Icons.event_outlined, size: 20),
                  btnText: LocalizationService.translate(
                    'Festivos',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => context.push('/festivos'),
                ),
                SettingTile(
                  icon: const Icon(Icons.cake_outlined, size: 20),
                  btnText: LocalizationService.translate(
                    'Eventos y cumpleaños',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => context.push('/eventos'),
                ),
                SettingTile(
                  icon: const Icon(Icons.category_outlined, size: 20),
                  btnText: LocalizationService.translate(
                    'Categorías',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => context.push('/categorias'),
                ),
                SettingTile(
                  icon: const Icon(Icons.import_export, size: 20),
                  btnText: 'Migrar desde Google Calendar',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MigrationWizard(),
                    ),
                  ),
                ),
                SettingTile(
                  icon: const Icon(Icons.calendar_month_outlined, size: 20),
                  btnText: LocalizationService.translate(
                    'Calendario del sistema',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => context.push('/calendario-sistema'),
                ),
                SettingTile(
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                  btnText: LocalizationService.translate(
                    'Exportar Pdf',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => context.push('/informes'),
                ),
                SizedBox(height: 10.h),
                SettingTitleTile(
                  LocalizationService.translate(
                    'Sobre Nosotros',
                    Localizations.localeOf(context),
                  ),
                ),
                SettingTile(
                  icon: const ImageIcon(AssetImage(MyIcon.notificationIcon)),
                  btnText: LocalizationService.translate(
                    'Información App',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => context.push('/about'),
                ),
                SettingTile(
                  icon: const Icon(Icons.privacy_tip_outlined, size: 20),
                  btnText: LocalizationService.translate(
                    'Opciones de privacidad',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => CalendarioAds.showPrivacyOptions(),
                ),
                SettingTile(
                  icon: const Icon(Icons.star_rate_outlined, size: 20),
                  btnText: LocalizationService.translate(
                    'Valora esta app',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () => AppLink.openStoreReview(),
                ),
                Divider(indent: 15.w, endIndent: 15.w),
                const SettingTitleTile('Proximamente...'),
                SettingTile(
                  icon: const ImageIcon(AssetImage(MyIcon.languageIcon)),
                  btnText: LocalizationService.translate(
                    'Idioma',
                    Localizations.localeOf(context),
                  ),
                  trailing: Text(settings.selectedLanguage.name),
                  onPressed: () {
                    context.push('/idioma');
                  },
                ),
                SettingTile(
                  icon: const ImageIcon(AssetImage(MyIcon.notificationIcon)),
                  btnText: LocalizationService.translate(
                    'Ajustes alarma',
                    Localizations.localeOf(context),
                  ),
                  onPressed: () {
                    MyCustomDialog.showPopUpInfo(
                      context: context,
                      description: LocalizationService.translate(
                        'En próximas actualizaciones estará disponible',
                        Localizations.localeOf(context),
                      ),
                      title: LocalizationService.translate(
                        'Pronto Disponible',
                        Localizations.localeOf(context),
                      ),
                    );
                  },
                ),
                SizedBox(height: 10.h),
                SettingTitleTile(
                  LocalizationService.translate(
                    'Cuenta',
                    Localizations.localeOf(context),
                  ),
                ),
                if (currentUser != null)
                  SettingTile(
                    icon: const Icon(Icons.account_circle_outlined, size: 20),
                    btnText: (currentUser.email?.isNotEmpty ?? false)
                        ? currentUser.email!
                        : LocalizationService.translate(
                            'Cuenta',
                            Localizations.localeOf(context),
                          ),
                    onPressed: () => context.push('/cuenta'),
                  )
                else ...[
                  SettingTile(
                    icon: const Icon(Icons.login, size: 20),
                    btnText: LocalizationService.translate(
                      'Login',
                      Localizations.localeOf(context),
                    ),
                    onPressed: () => context.push('/sincronizacion'),
                  ),
                  SettingTile(
                    icon: const Icon(Icons.person_add_alt_1, size: 20),
                    btnText: LocalizationService.translate(
                      'Registro',
                      Localizations.localeOf(context),
                    ),
                    onPressed: () =>
                        context.push('/sincronizacion?mode=register'),
                  ),
                ],
                SizedBox(height: 20.h),
                Divider(indent: 15.w, endIndent: 15.w),
              ],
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
