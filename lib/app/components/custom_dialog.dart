import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:calendario2/config/theme/my_fonts.dart';
import 'package:calendario2/config/theme/styles.dart';
import 'package:calendario2/config/util/date_utils.dart';
import 'package:calendario2/widgets/buttons/app_round_mini_btn.dart';
import 'package:calendario2/widgets/buttons/button_primary.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'ad_banner_slot.dart';

import '../../widgets/big_text.dart';

// Adaptador temporal compatible con las llamadas existentes.
// Usa el diálogo nativo de Flutter sin depender de un paquete externo.
enum DialogTransitionType { scale, fadeScale }

Future<T?> showAnimatedDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  DialogTransitionType? animationType,
  Curve? curve,
  Duration? duration,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: builder,
  );
}

class MyCustomDialog {
  static void myConfirmDialogBody({
    required BuildContext context,
    required String title,
    required String desc,
    btnCancelText = 'No',
    btnOkText = 'Si',
    circularColor,
    required Function onTapOK,
    required Function onTapCancel,
  }) {
    bool horizontal = 1.sh < 1.sw ? true : false;
    showAnimatedDialog(
      context: context,
      barrierDismissible: true,

      builder: (BuildContext dialogContext) {
        return AlertDialog(
          insetPadding: EdgeInsets.all(0.sp),
          titlePadding: EdgeInsets.all(0.sp),
          actionsAlignment: MainAxisAlignment.center,
          contentPadding: EdgeInsets.symmetric(
            vertical: 0.sp,
            horizontal: 3.sp,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20.0)),
          ),
          backgroundColor: Colors.transparent,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: 5.sp),
                  color: Colors.transparent,
                  width: horizontal ? 0.3.sw : 0.8.sw,
                  height: 250.h,
                  child: Stack(
                    alignment: AlignmentDirectional.topCenter,
                    children: [
                      Positioned(
                        top: 25.h,
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: 5.sp),
                          width: horizontal ? 0.26.sw : 0.7.sw,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20.r),
                            color: MyColors.backgroundLowAccent,
                          ),
                          child: Container(
                            width: horizontal ? 0.26.sw : 0.7.sw,
                            padding: EdgeInsets.symmetric(horizontal: 10.sp),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                55.verticalSpace,
                                FittedBox(
                                  child: BigText(
                                    text: title,
                                    color: MyColors.textColor,
                                  ),
                                ),
                                5.verticalSpace,
                                FittedBox(
                                  child: Center(
                                    child: Text(
                                      textAlign: TextAlign.center,

                                      desc,
                                      style: TextStyle(
                                        color: MyColors.cellTextColor,
                                      ),
                                    ),
                                  ),
                                ),
                                10.verticalSpace,
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    Flexible(
                                      child: AppRoundMiniBtn(
                                        text: btnOkText,
                                        color: Colors.green,
                                        onTap: () {
                                          onTapOK();
                                        },
                                      ),
                                    ),
                                    10.horizontalSpace,
                                    Flexible(
                                      child: AppRoundMiniBtn(
                                        text: btnCancelText,
                                        color: Colors.redAccent,
                                        onTap: () {
                                          onTapCancel();
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                10.verticalSpace,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        child: CircleAvatar(
                          minRadius: 26.r,
                          maxRadius: 38.r,
                          backgroundColor: MyColors.backgroundLowAccent,
                          child: Icon(
                            Icons.question_mark_sharp,
                            size: 38.sp,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 3,
                        child: CircleAvatar(
                          minRadius: 19.r,
                          maxRadius: 31.r,
                          backgroundColor: circularColor ?? Colors.green,
                          child: Icon(
                            Icons.question_mark_sharp,
                            size: 38.sp,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const AdBannerSlot(),
            ],
          ),
        );
      },

      animationType: DialogTransitionType.scale,
      curve: Curves.fastOutSlowIn,
      duration: const Duration(milliseconds: 900),
    );
  }

  static void alertaInfo(String msj, {required BuildContext context}) {
    BuildContext? dialogContext;
    showDialog(
      context: context,
      builder: (BuildContext innerContext) {
        dialogContext = innerContext;
        return AlertDialog(
          title: const Text('Mensaje de Información'),
          titlePadding: const EdgeInsets.all(10),
          titleTextStyle: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
          content: Text(msj),
          contentPadding: const EdgeInsets.all(10),
          contentTextStyle: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 15,
            fontWeight: FontWeight.normal,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding: const EdgeInsets.all(10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          icon: Icon(
            Icons.info,
            color: Theme.of(context).colorScheme.primary,
            size: MediaQuery.of(context).size.width * 0.1,
          ),
          elevation: 2,
          backgroundColor: Theme.of(context).colorScheme.surface,
          scrollable: false,
          insetPadding: const EdgeInsets.all(10),
        );
      },
    );
    Future.delayed(const Duration(seconds: 1), () {
      final activeDialogContext = dialogContext;
      if (activeDialogContext == null || !activeDialogContext.mounted) return;
      final route = ModalRoute.of(activeDialogContext);
      if (route == null || !route.isCurrent) return;
      Navigator.of(activeDialogContext).pop();
    });
  }

  static void alertaError(
    String msj, {
    required BuildContext context,
    int? duracion,
  }) {
    BuildContext? dialogContext;
    showDialog(
      context: context,
      builder: (BuildContext innerContext) {
        dialogContext = innerContext;
        return AlertDialog(
          title: const Text('Error'),
          titlePadding: const EdgeInsets.all(10),
          titleTextStyle: TextStyle(
            color: Theme.of(context).colorScheme.error,
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
          content: Text(msj, textAlign: TextAlign.center),
          contentPadding: const EdgeInsets.all(10),
          contentTextStyle: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 15.sp,
            fontWeight: FontWeight.normal,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding: const EdgeInsets.all(10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          icon: Icon(
            Icons.info,
            color: Theme.of(context).colorScheme.error,
            size: MediaQuery.of(context).size.width * 0.1,
          ),
          elevation: 2,
          backgroundColor: Theme.of(context).colorScheme.surface,
          scrollable: false,
          insetPadding: const EdgeInsets.all(10),
        );
      },
    );
    Future.delayed(Duration(seconds: duracion ?? 1), () {
      final activeDialogContext = dialogContext;
      if (activeDialogContext == null || !activeDialogContext.mounted) return;
      final route = ModalRoute.of(activeDialogContext);
      if (route == null || !route.isCurrent) return;
      Navigator.of(activeDialogContext).pop();
    });
  }

  static void showPopUpInfo({
    required BuildContext context,
    String? title,
    String? description,
    String? labelButton,
    Function()? onPress,
  }) {
    showAnimatedDialog(
      context: context,
      animationType: DialogTransitionType.fadeScale,
      curve: Curves.fastOutSlowIn,
      duration: const Duration(milliseconds: 900),
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Container(
            padding: EdgeInsets.fromLTRB(20.w.w, 20.w, 20.w, 4.w),
            decoration: BoxDecoration(
              borderRadius: Corners.smBorder,
              color: MyColors.backgroundLowAccent,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title ?? '',
                  style: CustomTextStyle.title.copyWith(fontSize: 16.w),
                  textAlign: TextAlign.center,
                ),
                verticalSpace(Insets.med),
                Text(
                  description ?? '',
                  style: CustomTextStyle.text,
                  textAlign: TextAlign.center,
                ),
                verticalSpace(Insets.xl),
                ButtonPrimary(
                  onTap: onPress ?? () => Navigator.of(context).pop(),
                  label: labelButton ?? 'OK',
                ),
                const AdBannerSlot(),
                SizedBox(height: 20.h),
              ],
            ),
          ),
        );
      },
    );
  }

  static void mostrarTask(Task nota, BuildContext context) {
    showAnimatedDialog(
      context: context,
      barrierDismissible: true,

      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: MyColors.menuCardBackground,
          shape: RoundedRectangleBorder(borderRadius: Corners.smBorder),
          elevation: 5,
          title: Text.rich(
            TextSpan(
              text:
                  '${DateTime.fromMillisecondsSinceEpoch(nota.startTimeMilliseconds!).formatDateYMMMd} : ',
              children: <TextSpan>[
                TextSpan(
                  text:
                      '  ${DateTime.fromMillisecondsSinceEpoch(nota.startTimeMilliseconds!).formatDateTime24H} h.',
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ),
          content: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                textAlign: TextAlign.start,

                TextSpan(
                  text: nota.title,
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              SizedBox(height: 5.h),
              Text.rich(
                TextSpan(
                  text: nota.notes,
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 14.sp,
                    fontWeight: FontWeight.normal,
                  ),
                ),
              ),
            ],
          ),
        );
      },

      animationType: DialogTransitionType.scale,
      curve: Curves.easeIn,
      duration: const Duration(milliseconds: 600),
    );
    final navigator = Navigator.of(context);
    Future.delayed(const Duration(seconds: 2), () {
      if (navigator.mounted && navigator.canPop()) navigator.pop();
    });
  }
}
