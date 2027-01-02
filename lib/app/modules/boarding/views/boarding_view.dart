import 'package:calendario2/app/components/calendar_page.dart';
import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:calendario2/config/theme/theme_provider.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:introduction_screen/introduction_screen.dart';

import '../../../../config/theme/styles.dart';
import '../../../../config/util/constant.dart';
import '../../../data/local/app_storage.dart';

class BoardingView extends ConsumerStatefulWidget {
  const BoardingView({super.key});

  @override
  ConsumerState<BoardingView> createState() => _BoardingViewState();
}

class _BoardingViewState extends ConsumerState<BoardingView> {
  bool get _on => ref.watch(themeModeProvider) == ThemeMode.light;

  Color get _ink => _on ? Colors.black87 : Colors.white;
  PageDecoration get _page => pageDecoration.copyWith(
    titleTextStyle: TextStyle(
      color: _ink,
      fontSize: 25.sp,
      fontWeight: FontWeight.w700,
    ),
    bodyTextStyle: TextStyle(color: _ink, fontSize: 16),
  );
  String get temaString => _on ? 'Claro' : 'Oscuro';

  Future<void> _toggleTheme() => ref.read(themeModeProvider.notifier).toggle();

  PageViewModel _example(
    String title,
    String asset,
    IconData icon,
    List<String> lines,
  ) => PageViewModel(
    decoration: _page,
    title: title,
    bodyWidget: CalendarEntrance(
      child: Column(
        children: [
          CalendarCard(
            child: Column(
              children: [
                for (final line in lines)
                  ListTile(leading: Icon(icon), title: Text(line)),
              ],
            ),
          ),
          TextButton.icon(
            icon: const Icon(Icons.play_circle_outline),
            label: const Text('Ver demostración'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (ctx) => Dialog(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Image.asset(
                        'assets/other/$asset.gif',
                        fit: BoxFit.contain,
                        semanticLabel: title,
                        errorBuilder: (_, _, _) =>
                            const Text('Demostración no disponible'),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cerrar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  List<PageViewModel> get listPagesViewModel => [
    PageViewModel(
      decoration: _page,
      title: 'Calendario',
      body: "Organiza tus turnos, consulta tu cuadrante y guarda notas con recordatorios.\n\nDesliza hacia la izquierda para empezar. Podrás volver a este tutorial desde Ayuda.",
    ),
    PageViewModel(
      decoration: _page,
      title: 'Tipos de turno',
      body: 'En el menú, abre Tipos de turno. Puedes usar los que ya tienes o crear otros con su propio horario y color.\n\nMantén pulsado un día del calendario para añadir un turno. Antes de guardar, revisa la fecha y el calendario de destino.',
    ),
    _example('Un día de trabajo', 'turnos', Icons.schedule, [
      'Mañana · 08:00 – 16:00',
      'Martes 12',
      'Calendario de trabajo',
    ]),
    PageViewModel(
      decoration: _page,
      title: 'Cuadrantes',
      body: 'En Cuadrantes, crea el ciclo completo con los días de trabajo y descanso en orden. También puedes partir de una imagen y revisar lo que se ha reconocido.\n\nLa fecha de inicio corresponde al primer turno. Comprueba en la vista previa que coincide con tu horario antes de guardar.',
    ),
    _example('Un ciclo de cuatro días', 'Cuadrantes', Icons.repeat, [
      'Día 1 · Mañana',
      'Día 2 · Tarde',
      'Día 3 · Noche',
      'Día 4 · Libre',
    ]),
    PageViewModel(
      decoration: _page,
      title: 'Notas',
      body: 'Selecciona un día y añade una nota. Elige el calendario donde quieres guardarla. Puedes añadir una ubicación o marcarla como importante.\n\nDesde Notas, usa la búsqueda y los filtros para encontrarla y editarla.',
    ),
    _example('Una nota personal', 'Notas', Icons.note_alt_outlined, [
      'Cita con el dentista',
      'Jueves 14 · 17:30',
      'Calendario personal',
    ]),
    PageViewModel(
      decoration: _page,
      title: 'Mis calendarios',
      body: 'Puedes usar la app en local sin cuenta. Para compartir, inicia sesión en Mis calendarios y elige qué calendario quieres compartir.\n\nRevisa los permisos antes de enviar la invitación. Compartir el calendario familiar no da acceso al de trabajo.',
    ),
    PageViewModel(
      decoration: PageDecoration(
        imageFlex: 2,
        footerFlex: 0,
        titleTextStyle: TextStyle(color: _ink, fontSize: 25.sp),
        titlePadding: EdgeInsets.only(top: 16.h, bottom: 14.h),
        bodyTextStyle: TextStyle(
          color: _ink,
          fontWeight: FontWeight.w400,
          fontSize: 16,
        ),
        // pageColor: Colors.white,
        imagePadding: EdgeInsets.only(top: 36.h, bottom: 4.h),
      ),
      title: "Configuración",
      body:
          "Elige el tema claro u oscuro. Puedes cambiarlo después en Ajustes.",
      image: _on
          ? Image.asset('assets/other/claro.png')
          : Image.asset('assets/other/oscuro.png'),

      footer: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            ListTile(
              title: Text(
                'Tema de la aplicación: $temaString',
                style: TextStyle(color: _ink),
              ),
              trailing: Switch(onChanged: (_) => _toggleTheme(), value: _on),
            ),
          ],
        ),
      ),
      // bodyWidget: const Center(
      //   child: Padding(
      //     padding: EdgeInsets.all(16.0),
      //     child: Text(
      //       'You can track your progress through the calendar view in every habit or on the statistics page.',
      //       textAlign: TextAlign.center,
      //       style: TextStyle(fontSize: 18),
      //     ),
      //   ),
      // ),boar
    ),
  ];

  @override
  Widget build(BuildContext context) {
    // El botón OK va en la barra inferior del IntroductionScreen; sin este
    // margen queda bajo la barra de navegación virtual en Android.
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bg = CalendarSurfaces.background(!_on);
    final overlay = ThemeData.estimateBrightnessForColor(bg) == Brightness.light
        ? SystemUiOverlayStyle.dark
        : SystemUiOverlayStyle.light;
    return CalendarEntrance(
      child: Stack(
        fit: StackFit.expand,
        children: [
          IntroductionScreen(
            globalBackgroundColor: bg,
            dotsDecorator: DotsDecorator(
              size: Size(6, 6),
              spacing: const EdgeInsets.symmetric(horizontal: 2),
              activeSize: Size(16, 6),
              color: _ink.withValues(alpha: .18),
              activeColor: CalendarSurfaces.accent(!_on),
              activeShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(25)),
              ),
            ),
            dotsContainerDecorator: const ShapeDecoration(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
            ),
            curve: Curves.easeOutCubic,
            animationDuration: CalendarSurfaces.motion(context).inMilliseconds
                .clamp(1, 1000),
            skipOrBackFlex: 0,
            nextFlex: 0,
            controlsPadding: EdgeInsets.fromLTRB(10, 10, 10, 10 + bottomInset),
            pages: listPagesViewModel,
            done: Text(
              "OK",
              style: TextStyle(color: _ink, fontWeight: FontWeight.w600),
            ),
            onDone: () {
              AppStorage.write(key: appFirstTimeOpen, value: 'true');
              // calendarController.onInit();
              context.go('/home');
              // if (Provider.of<SettingsManager>(context, listen: false)
              //     .getSeenOnboarding) {
              //   Navigator.pop(context);
              // } else {
              //   Provider.of<SettingsManager>(context, listen: false)
              //       .setSeenOnboarding = true;
              // }
            },
            next: Icon(Icons.arrow_forward, color: _ink),
            showSkipButton: true,
            skip: Text("Saltar", style: TextStyle(color: _ink)),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.viewPaddingOf(context).top,
            child: IgnorePointer(
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: overlay,
                child: ColoredBox(color: bg),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
