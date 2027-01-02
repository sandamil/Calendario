import 'package:material_ui/material_ui.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:calendario2/widgets/custom_text.dart';

const _info = "Botón menú:";
const _info2 =
    "Desde este botón accedes al menú, donde encontrarás Cuadrantes, Tipos de turno, Notas, Informes, Sincronización, Recompensas, Ayuda y Ajustes";
const _info5 = "Calendario";
const _info6 =
    "En el calendario aparecen los turnos de tu cuadrante creado y las notas guardadas."
    "\nPuedes cambiar entre las vistas Mes, Semana y Agenda desde los tres puntos de arriba a la derecha."
    "\nAl pulsar cada día verás debajo su agenda con los turnos y las notas de ese día"
    "\nSi mantienes pulsado encima de algún día podrás añadir de forma rápida un turno o una nota";
const _info7 = "Agenda del día";
const _info8 =
    "Aquí aparecerán los turnos y las notas guardados del día que selecciones en el calendario.";
const _info9 =
    "Pulsando en cada nota te llevará a una pantalla con toda la información de esta y donde la podrás editar."
    "\n\nSi deslizas la nota hacia la izquierda aparecerán Compartir y Eliminar.";

class InicioListTarget {
  InicioListTarget();

  List<TargetFocus> createTargets(
    GlobalKey? calKeys1,
    GlobalKey? calKeys2,
    GlobalKey? calKeys3,
    GlobalKey? calKeys4,
  ) {
    List<TargetFocus> targets = [];
    targets.add(
      TargetFocus(
        identify: "Target 6",
        keyTarget: calKeys1,
        shape: ShapeLightFocus.Circle,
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
                    _info,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 26.sp,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(2.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(height: 2.h),
                      CustomTextWidget(
                        data: _info2,
                        // style: GoogleFonts.lato(),
                        color: Colors.white,
                        textAlign: TextAlign.center,
                        fontSize: 20.sp,
                      ),
                      // CustomTextWidget(
                      //   data:
                      //       "Si mantienes pulsado cualquier dia del calendario aparecera tambien un meno para añadir notas o cuando los tengas creados, cambiar el tipo de turno o dia para la fecha donde mantienes pulsado.",
                      //   style: GoogleFonts.lato(),
                      //   color: Colors.white,
                      //   textAlign: TextAlign.center,
                      //   fontSize: 20.sp,
                      // ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    targets.add(
      TargetFocus(
        identify: "Target 3",
        keyTarget: calKeys3,
        contents: [
          TargetContent(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 1),
            align: ContentAlign.top,
            child: Text(
              _info5,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.90),
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          TargetContent(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 1),

            align: ContentAlign.bottom,
            child: SingleChildScrollView(
              child: SizedBox(
                height: 200.h,
                child: CustomTextWidget(
                  data: _info6,
                  // style: GoogleFonts.lato(),
                  color: Colors.white,
                  textAlign: TextAlign.center,
                  fontSize: 16.sp,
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
        identify: "Target 4",
        keyTarget: calKeys4,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: EdgeInsets.only(bottom: 14.h),
                    child: Text(
                      _info7,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.90),
                        fontSize: 26.sp,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  CustomTextWidget(
                    data: _info8,
                    // style: GoogleFonts.lato(),
                    color: Colors.white,
                    textAlign: TextAlign.center,
                    fontSize: 20.sp,
                  ),
                  CustomTextWidget(
                    data: _info9,
                    // style: GoogleFonts.lato(),
                    color: Colors.white,
                    textAlign: TextAlign.center,
                    fontSize: 20.sp,
                  ),
                ],
              ),
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
      ),
    );

    return targets;
  }
}
