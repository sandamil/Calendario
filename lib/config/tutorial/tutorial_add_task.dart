import 'package:material_ui/material_ui.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:calendario2/config/theme/my_colors.dart';
import 'package:calendario2/widgets/custom_text.dart';

const _info = "Título del evento";
const _info2 =
    "Aquí añades el título de la nota que quieras guardar. "
    "\n\n Es importante, por qué, este título se mostrara en la pantalla de inicio de calendario el día que lo guardes y también en la pantalla donde se muestran todas las notas."
    "\n\nTambién será el utilizado a la hora de buscar una nota, entre todas las guardadas, con el motor de búsqueda de la app";
const _info3 = "Hora de Inicio y de Fin";
const _info4 = "Marca la fecha y hora en la que quieres que se guarde la nota";
const _info5 =
    "La hora de inicio también será la predeterminada "
    "si decides poner un recordatorio en el siguiente paso, lo podrás modificar después.";
const _info6 = "Recordatorio";
const _info7 =
    "Pulsa Recordatorio para elegir si quieres que te avise la aplicación de tu nota, o si prefieres que no te avise."
    "\nSe abre una ventana donde eliges Sin recordatorio, Notificación o Alarma, la hora del aviso y cuántos minutos antes quieres recibirlo.";
const _info8 = "Recuerda:";
const _info9 =
    "Hay dos tipos de aviso: Notificación (un aviso normal en el móvil) y Alarma."
    "\nLas notificaciones y alarmas se programan en el dispositivo y llegan aunque cierres la app; en Android, para el modo Alarma puede ser necesario permitir las alarmas exactas en los ajustes del sistema.";
const _info10 = "Marcar como importante";
const _info11 =
    "Marca como importante la nota deseada, esta opción además de marcar como importante una nota, sirve para filtrar en el listado de notas solo las importantes";
const _info12 = "Ubicación y observaciones";
const _info13 = "En estos dos campos puedes insertar el texto que necesites.";
const _info14 =
    "En el de ubicación se recomienda un texto corto como un lugar o ubicacion."
    "\nEn observaciones puedes escribir un resumen o texto más amplio, se mostrará en el detalle de la nota, "
    "tanto si la abres desde la pantalla principal como desde el listado de notas";
const _info15 = "Tutorial ayuda";
const _info16 =
    "Este tutorial solo se vera de forma automática la primera vez que abres esta pantalla tras la instalación de la app.";
const _info17 =
    "Puedes pulsar este botón si en algún momento quieres volver a verlo.";

class ListTargetAddTask {
  ListTargetAddTask();

  List<TargetFocus> createTargets(
    GlobalKey? keyButton13,
    GlobalKey? keyButton14,
    GlobalKey? keyButton15,
    GlobalKey? keyButton16,
    GlobalKey? keyButton17,
    GlobalKey? keyNotasAyuda,
  ) {
    List<TargetFocus> targets = [];
    targets.add(
      TargetFocus(
        identify: "Target 13",
        keyTarget: keyButton13,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SizedBox(height: 2.h),
                Padding(
                  padding: EdgeInsets.all(1.h),
                  child: Text(
                    _info,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 25.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          TargetContent(
            align: ContentAlign.bottom,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SizedBox(height: 2.h),
                Padding(
                  padding: EdgeInsets.all(2.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      CustomTextWidget(
                        data: _info2,
                        // style: GoogleFonts.lato(),
                        color: Colors.white,
                        textAlign: TextAlign.center,
                        fontSize: 19.sp,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
      ),
    );
    targets.add(
      TargetFocus(
        identify: "Target 14",
        keyTarget: keyButton14,
        contents: [
          TargetContent(
            align: ContentAlign.bottom,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SizedBox(height: 2.h),
                Padding(
                  padding: EdgeInsets.all(1.h),
                  child: Text(
                    _info3,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 26.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(2.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(height: 2.h),
                      CustomTextWidget(
                        data: _info4,
                        // style: GoogleFonts.lato(),
                        color: Colors.white,
                        textAlign: TextAlign.center,
                        fontSize: 20.sp,
                      ),
                      CustomTextWidget(
                        data: _info5,
                        // style: GoogleFonts.lato(),
                        color: Colors.white,
                        textAlign: TextAlign.center,
                        fontSize: 20.sp,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
      ),
    );
    targets.add(
      TargetFocus(
        identify: "Target 15",
        keyTarget: keyButton15,
        contents: [
          TargetContent(
            align: ContentAlign.bottom,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Text(
                  _info6,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.90),
                    fontSize: 26.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                Padding(
                  padding: EdgeInsets.only(top: 5.h),
                  child: CustomTextWidget(
                    data: _info7,
                    // style: GoogleFonts.lato(),
                    color: Colors.white,
                    textAlign: TextAlign.center,
                    fontSize: 18.sp,
                  ),
                ),
              ],
            ),
          ),
          TargetContent(
            align: ContentAlign.top,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Text(
                  _info8,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: accentColor,
                    fontSize: 26.sp,
                  ),
                  textAlign: TextAlign.start,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 0.0),
                  child: CustomTextWidget(
                    data: _info9,
                    // style: GoogleFonts.lato(),
                    color: Colors.white,
                    textAlign: TextAlign.center,
                    fontSize: 20.sp,
                  ),
                ),
              ],
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
      ),
    );
    targets.add(
      TargetFocus(
        identify: "Target 16",
        keyTarget: keyButton16,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            child: Container(
              padding: const EdgeInsets.only(top: 10.0),
              height: 290.h,
              child: SingleChildScrollView(
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        _info10,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.90),
                          fontSize: 26.sp,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    CustomTextWidget(
                      data: _info11,
                      // style: GoogleFonts.lato(),
                      color: Colors.white,
                      textAlign: TextAlign.center,
                      fontSize: 20.sp,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
      ),
    );
    targets.add(
      TargetFocus(
        identify: "Target 17",
        keyTarget: keyButton17,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                const SizedBox(height: 25),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(
                    _info12,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 26.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                CustomTextWidget(
                  data: _info13,
                  // style: GoogleFonts.lato(),
                  color: Colors.white,
                  textAlign: TextAlign.center,
                  fontSize: 20.sp,
                ),
              ],
            ),
          ),
          TargetContent(
            align: ContentAlign.bottom,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.only(top: 1.h),
                  child: CustomTextWidget(
                    data: _info14,
                    // style: GoogleFonts.lato(),
                    color: Colors.white,
                    textAlign: TextAlign.center,
                    fontSize: 20.sp,
                  ),
                ),
              ],
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
      ),
    );
    targets.add(
      TargetFocus(
        identify: "Target NotasAyuda",
        keyTarget: keyNotasAyuda,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                const SizedBox(height: 25),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(
                    _info15,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 26.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                CustomTextWidget(
                  data: _info16,
                  // style: GoogleFonts.lato(),
                  color: Colors.white,
                  textAlign: TextAlign.center,
                  fontSize: 20.sp,
                ),
              ],
            ),
          ),
          TargetContent(
            align: ContentAlign.left,
            child: CustomTextWidget(
              data: _info17,
              // style: GoogleFonts.lato(),
              color: Colors.white,
              textAlign: TextAlign.center,
              fontSize: 20.sp,
            ),
          ),
        ],
        shape: ShapeLightFocus.Circle,
      ),
    );
    return targets;
  }
}
