import 'package:flutter/services.dart';

import 'package:calendario2/config/theme/my_colors.dart';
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
      fontSize: 30.sp,
      fontWeight: FontWeight.w700,
    ),
    bodyTextStyle: TextStyle(color: _ink, fontSize: 18.w),
  );
  String get temaString => _on ? 'Claro' : 'Oscuro';

  Future<void> _toggleTheme() => ref.read(themeModeProvider.notifier).toggle();

  List<PageViewModel> get listPagesViewModel => [
    PageViewModel(
      decoration: _page,
      title: 'Calendario',
      body: "Organiza tus turnos, consulta tu cuadrante y guarda notas con recordatorios.\n\nDesliza hacia la izquierda para empezar. Podrás volver a este tutorial desde Ayuda.",
    ),
    PageViewModel(
      decoration: _page,
      title: 'Tutorial',
      body:
          "Como usar la app:\n\n"
          "Para marcar los días que trabajas o que quieres resaltar, en el calendario, tenemos que crear primero los tipos de días que queremos añadir."
          "\n\nDesde el botón de menú accedemos a Tipos de turno, y aquí creamos los tipos de día, o turnos que vamos a usar de forma predefinida."
          "\nPuedes crear diferentes tipos de día. Mañana, Tarde, Noche y Libre ya están creados y puedes usarlos. podrías añadir otros como Vacaciones, Baja, Partido... "
          "\nLo que necesites "
          "\nEstos son los días que vas a poder elegir para crear tu cuadrante, y también para añadir al calendario al mantener pulsado sobre cualquier día."
          "\nEn la siguiente pantalla tienes video explicativo",
    ),
    PageViewModel(
      decoration: pageDecorationFullScreen,
      title: "",
      body: "",
      image: Image.asset(
        'assets/other/turnos.gif',
        errorBuilder: (_, _, _) => const Icon(Icons.schedule, size: 72),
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
    PageViewModel(
      decoration: _page,
      title: 'Cuadrantes',
      body:
          "Vamos a verlos:\n\n"
          "Desde el menú cuadrante, creas una lista de días para un turno completo que se repetirá en el calendario. Le pones un nombre y añades los días en orden, uno a uno (trabajo y descansos), con el botón +; la pantalla te muestra el patrón que se repetirá y una vista previa de los primeros días."
          "\nSi tu turno, por ejemplo, se repite cada 10 días, tienes que hacer una lista con esos 10 días."
          "\n\nCuando tengas el listado de días hecho, añades la fecha de inicio, esta es la fecha en la que se añadirá el primer día del cuadrante o lista que acabas de crear"
          "\nLa fecha de fin es la fecha en la que quieres que se dejen de marcar los días en el calendario, solo indica el ultimo día del calendario que se marcara con ese cuadrante. por defecto se añade un año, si no la cambias"
          "\nTambién puedes crear una lista con solo un día, para marcar varios dias del calendario. Esto es util por ejemplo para marcar 15 dias de vacaciones en el calendario."
          "\nEn la siguiente pantalla lo veras en un video.",
    ),
    PageViewModel(
      decoration: pageDecorationFullScreen,

      title: "",
      body: "",
      image: Image.asset(
        'assets/other/Cuadrantes.gif',
        errorBuilder: (_, _, _) => const Icon(Icons.calendar_month, size: 72),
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
    PageViewModel(
      decoration: _page,
      title: 'Notas',
      body:
          "No te olvides nada:\n\n"
          "Desde el menú puedes acceder a la pantalla Notas, donde puedes crear y gestionar las notas y tareas pendientes o completadas"
          "\nPodrás añadir tantas como desees al día seleccionado, las puedes borrar y editar, también desde la pantalla principal pulsando o deslizando la nota debajo del calendario, donde se muestran las notas para el día seleccionado."
          "\nEn la pantalla notas tienes un buscador por si necesitas buscar una o varias notas entre todas las guardadas y así poder consultarla o editarla de forma rápida."
          "\nTambién tiene un botón donde filtraras y se mostraran solo las marcadas como importantes si esta activado o todas si no lo esta."
          "\nA todas las notas les puedes añadir un recordatorio: pulsa en Recordatorio, elige la hora y cuántos minutos antes quieres el aviso, y el tipo, Notificación o Alarma. En el campo de ubicación puedes escribir un sitio y abrirlo en Google Maps desde el detalle de la nota."
          "\nAhora vas a ver todo esto en un video",
    ),
    PageViewModel(
      decoration: pageDecorationFullScreen,

      title: "",
      body: "",
      image: Image.asset(
        'assets/other/Notas.gif',
        errorBuilder: (_, _, _) => const Icon(Icons.note_alt, size: 72),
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
    PageViewModel(
      decoration: _page,
      title: 'Calendario compartido',
      body:
          "Si quieres, puedes compartir tu calendario con otras personas:\n\n"
          "Crea tu cuenta o inicia sesión desde Sincronización (en el menú) y comparte un cuadrante: se sincronizarán sus turnos y tus notas en tiempo real. Las demás personas se unen con el código de invitación que compartas.\n\n"
          "El acceso con cuenta se activa con un código (desde Recompensas o facilitado por el administrador). Sin cuenta, la app funciona igual en local en tu dispositivo.",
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
          fontSize: 18.w,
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
    final bg = _on ? const Color(0xfffafafa) : const Color(0xff303030);
    final overlay = ThemeData.estimateBrightnessForColor(bg) == Brightness.light
        ? SystemUiOverlayStyle.dark
        : SystemUiOverlayStyle.light;
    return Stack(
      fit: StackFit.expand,
      children: [
        IntroductionScreen(
          globalBackgroundColor: bg,
          dotsDecorator: const DotsDecorator(
            size: Size(10, 10),
            activeSize: Size(40, 10),
            color: primaryColorTransparente,
            activeColor: primaryColor,
            activeShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(25)),
            ),
          ),
          dotsContainerDecorator: const ShapeDecoration(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
          ),
          curve: Curves.fastLinearToSlowEaseIn,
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
    );
  }
}
