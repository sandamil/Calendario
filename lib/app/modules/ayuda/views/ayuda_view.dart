import 'package:calendario2/app/components/calendar_page.dart';

import 'release_news.dart';

import 'package:calendario2/config/util/app_link.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calendario2/app/controllers/ads_provider.dart';

import 'package:calendario2/app/modules/ayuda/views/widgets/ayuda_group_widget.dart';
import 'package:calendario2/app/modules/ayuda/views/widgets/ayuda_row_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:url_launcher/url_launcher_string.dart';

import 'pages/feedback_screen.dart';

Future<void> _launchGmail() async {
  final Uri params = Uri(
    scheme: 'mailto',
    path: 'ajatsoft@gmail.com',
    query: 'subject=Calendario',
  );
  await launchUrlString(params.toString());
}

Future<void> _launchX() async {
  await launchUrlString('https://x.com/ajatsoft');
}

void _giveFeedbackClicked(BuildContext context) {
  showModalBottomSheet<void>(
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    context: context,
    clipBehavior: Clip.antiAlias,
    builder: (context) =>
        SizedBox(height: 600.h, child: const FeedbackScreen()),
  );
}

Future<void> _onRateThisAppPress() => AppLink.openStoreReview();

class AyudaView extends StatelessWidget {
  const AyudaView({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !(!kIsWeb && defaultTargetPlatform == TargetPlatform.android),
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if ((!kIsWeb && defaultTargetPlatform == TargetPlatform.android)) {
          ProviderScope.containerOf(
            context,
            listen: false,
          ).read(adsProvider.notifier).ensureHomeBanner();
          context.go('/home');
        }
      },
      child: CalendarPage(
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: Icon(Icons.home_outlined),
              onPressed: () {
                ProviderScope.containerOf(
                  context,
                  listen: false,
                ).read(adsProvider.notifier).ensureHomeBanner();
                context.go('/home');
              },
            ),
            centerTitle: true,
            elevation: 0.0,
            clipBehavior: Clip.antiAlias,
            title: Text('Ayuda'),
          ),
          body: Container(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SettingsGroup(
                    title: "Wiki",
                    children: [
                      AyudaRowWidget(
                        icon: Icons.campaign_outlined,
                        title: "Novedades",
                        subtitle: "Vuelve a ver los cambios de la última actualización.",
                        onTap: () => ReleaseNews.show(context),
                      ),
                      AyudaRowWidget(
                        icon: Icons.menu_book_outlined,
                        title: "Consultar la Wiki",
                        subtitle: "Documentación completa y buscable de todas las funciones de la app, sin conexión.",
                        onTap: () => context.push('/wiki'),
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  SettingsGroup(
                    title: "Tutorial",
                    children: [
                      AyudaRowWidget(
                        icon: Icons.auto_stories_outlined,
                        title: "Resumen",
                        subtitle: "Vuelve a ver la guía de bienvenida.",
                        onTap: () => context.push('/boarding'),
                      ),
                      AyudaRowWidget(
                        icon: Icons.play_circle_outline,
                        title: "Videotutoriales",
                        subtitle: "Aprende con ejemplos en vídeo.",
                        onTap: () => context.push('/videotutoriales'),
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  SettingsGroup(
                    title: "Comentarios",
                    children: [
                      AyudaRowWidget(
                        icon: Icons.chat_bubble_outline,
                        title: "Escribir un comentario",
                        subtitle: "Prepara un correo con tus sugerencias.",
                        onTap: () => _giveFeedbackClicked(context),
                      ),
                      AyudaRowWidget(
                        icon: Icons.star_border,
                        title: "Valora la app",
                        subtitle: "Comparte tu experiencia en Play Store",
                        onTap: _onRateThisAppPress,
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  SettingsGroup(
                    title: "Contacto",
                    children: [
                      AyudaRowWidget(
                        icon: Icons.mail_outline,
                        title: "Correo",
                        subtitle: "Contacta con nosotros por email para cualquier duda, sugerencia o reportar algún error.",
                        onTap: () => _launchGmail(),
                      ),
                      AyudaRowWidget(
                        icon: Icons.alternate_email,
                        title: "X",
                        subtitle: "Síguenos para conocer todas las novedades o comunícate con nosotros a través de X",
                        onTap: () => _launchX(),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
