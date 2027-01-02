import 'package:calendario2/config/util/assets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:calendario2/widgets/custom_text.dart';

const _info = 'Notas';
const _info2 =
    'Toca Añadir nota para crear una. Las pendientes aparecen primero. Toca una tarjeta para abrirla o deslízala a la izquierda para compartirla o eliminarla.';
const _info3 = 'Solo importantes';
const _info4 =
    'Toca la bandera para ver las notas importantes. Tócala de nuevo para quitar este filtro.';
const _info5 = 'Buscar notas';
const _info6 =
    'Escribe parte del título. Puedes combinar la búsqueda con una categoría y la bandera. Pulsa Limpiar filtros para volver a ver todas las notas.';
const _info7 = 'Ayuda';
const _info8 = 'Toca este botón para repetir el tutorial.';
const _info9 =
    "Este tutorial solo se vera de forma automática la primera vez que abres esta pantalla tras la instalación de la app.";

class ListTargetTask {
  ListTargetTask();

  List<TargetFocus> createTargets(
    GlobalKey? keyButton10,
    GlobalKey? keyButton11,
    GlobalKey? keyButton12,
    GlobalKey? keyNotasListAyuda,
  ) {
    List<TargetFocus> targets = [];
    targets.add(
      TargetFocus(
        identify: "Target 1",
        keyTarget: keyButton10,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Image.asset(AppAsset.imageTutorial('Notas1.png')),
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
        identify: "Target 11",
        keyTarget: keyButton11,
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
        identify: "Target 12",
        keyTarget: keyButton12,
        contents: [
          TargetContent(
            align: ContentAlign.bottom,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Text(
                  _info5,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.90),
                    fontSize: 26.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10.0),
                  child: CustomTextWidget(
                    data: _info6,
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
        identify: "Target NotasListAyuda",
        keyTarget: keyNotasListAyuda,
        shape: ShapeLightFocus.Circle,
        contents: [
          TargetContent(
            align: ContentAlign.left,
            child: Container(
              padding: EdgeInsets.only(top: 26.h),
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
          ),
          TargetContent(
            align: ContentAlign.bottom,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                const SizedBox(height: 25),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: CustomTextWidget(
                    data: _info8,
                    color: Colors.white,
                    textAlign: TextAlign.center,
                    fontSize: 20.sp,
                  ),
                ),
                CustomTextWidget(
                  data: _info9,
                  style: const TextStyle(),
                  color: Colors.white,
                  textAlign: TextAlign.center,
                  fontSize: 20.sp,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return targets;
  }
}
