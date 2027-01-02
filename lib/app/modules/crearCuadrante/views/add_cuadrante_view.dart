import '../../roster/wizard.dart';

import 'package:flutter/foundation.dart';

import 'package:calendario2/app/components/custom_dialog.dart';
import 'package:calendario2/app/controllers/tutorial_provider.dart';
import 'package:calendario2/app/controllers/ads_provider.dart';
import 'package:calendario2/app/modules/crearTurno/views/widgets/input_field.dart';
import 'package:calendario2/app/modules/crearCuadrante/widgets/beautiful_alert_dialog.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:calendario2/config/theme/my_fonts.dart';
import 'package:calendario2/config/util/hex_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../data/local/my_shared_pref.dart';
import '../../../../config/util/app_icons.dart';
import '../providers/crear_cuadrante_provider.dart';
import '../services/rotation_engine.dart';

class AddCuadranteView extends ConsumerStatefulWidget {
  const AddCuadranteView({super.key});

  @override
  ConsumerState<AddCuadranteView> createState() => _AddCuadranteViewState();
}

class _AddCuadranteViewState extends ConsumerState<AddCuadranteView> {
  late final TextEditingController _cuadranteNameController;

  @override
  void initState() {
    super.initState();
    _cuadranteNameController = TextEditingController(
      text: ref.read(crearCuadranteProvider).cuadranteName,
    );
  }

  @override
  void dispose() {
    _cuadranteNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tutorialController = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(tutorialControllerProvider);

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
      child: GestureDetector(
        onTap: () {
          /*This method here will hide the soft keyboard.*/
          FocusScope.of(context).requestFocus(FocusNode());
        },
        child: Consumer(
          builder: (context, ref, child) {
            final state = ref.watch(crearCuadranteProvider);
            final notifier = ref.read(crearCuadranteProvider.notifier);
            final previewEnd = state.inicialDate.add(const Duration(days: 6));
            final previewRows =
                state.list.isEmpty || state.endDate.isBefore(state.inicialDate)
                ? const <dynamic>[]
                : RotationEngine.generate(
                    pattern: RotationPattern(
                      name: state.cuadranteName.trim().isEmpty
                          ? 'Vista previa'
                          : state.cuadranteName,
                      offsetDays: 0,
                      steps: state.list
                          .map((turno) => RotationStep(shift: turno, days: 1))
                          .toList(growable: false),
                    ),
                    start: state.inicialDate,
                    end: state.endDate.isBefore(previewEnd)
                        ? state.endDate
                        : previewEnd,
                  );

            // Iniciar el tutorial cuando la pantalla y sus botones ya estén montados.
            if (!state.firstTime && MySharedPref.getTutoCuadranteFirst()) {
              WidgetsBinding.instance.addPostFrameCallback((_) async {
                if (!context.mounted || !MySharedPref.getTutoCuadranteFirst()) {
                  return;
                }

                // Puede haber varios callbacks pendientes por reconstrucciones.
                // Solo el primero debe iniciar el tutorial.
                if (ref.read(crearCuadranteProvider).firstTime) {
                  return;
                }

                notifier.setFirstTime(true);
                await tutorialController.firstInstall(
                  'cuadrante',
                  context: context,
                  onCuadranteTutorialFinished: () {
                    notifier.setFirstTime(false);
                  },
                );
              });
            }

            return Scaffold(
              appBar: AppBar(
                elevation: 0,
                toolbarHeight: 58.h,
                titleSpacing: 2.w,
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                centerTitle: false,
                leading: IconButton(
                  icon: Icon(Icons.home, color: primaryColor, size: 26.sp),
                  onPressed: () {
                    ProviderScope.containerOf(
                      context,
                      listen: false,
                    ).read(adsProvider.notifier).ensureHomeBanner();

                    context.go('/home');
                  },
                ),
                title: Text(
                  'Crear Cuadrante',
                  style: CustomTextStyle.appBarTitle(context: context),
                ),
                actions: <Widget>[
                  IconButton(
                    tooltip: 'Reconocer cuadrante',
                    icon: const Icon(Icons.document_scanner_outlined),
                    onPressed: () => openRoster(context),
                  ),
                  IconButton(
                    onPressed: state.canSubmit
                        ? () async {
                            if (state.cuadranteName.isEmpty) {
                              MyCustomDialog.alertaError(
                                'Es necesario añadir nombre al cuadrante',
                                context: context,
                              );
                              return;
                            }
                            //Todo carcgar primera pagina de calendario
                            showAlertLoadingDialog(context);
                            await notifier.cuadranteLoad();
                          }
                        : () => alertDialog(context),
                    icon: state.canSubmit
                        ? Icon(Icons.done, color: Colors.green, size: 24.sp)
                        : Icon(
                            Icons.done_outline,
                            color: primaryColor.withValues(alpha: 0.4),
                            size: 24.sp,
                          ),
                    key: state.firstTime ? tutorialController.keyButton5 : null,
                  ),
                ],
              ),
              body: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(height: 1.h),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Padding(
                          padding: EdgeInsets.fromLTRB(16.w, 8.h, 8.w, 0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: <Widget>[
                              Text(
                                "Pulsa aqui para ver como crear cuadrante.",
                                style: TextStyle(fontSize: 12.sp),
                              ),
                              IconButton(
                                icon: const AppIcon(
                                  AppIcons.informacion,
                                  color: Colors.green,
                                ),
                                tooltip: '',
                                onPressed: () {
                                  notifier.setFirstTime(true);

                                  tutorialController.showTutorial(
                                    context,
                                    'cuadrante',
                                    onCuadranteTutorialFinished: () {
                                      notifier.setFirstTime(false);
                                    },
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16.w,
                            vertical: 8.h,
                          ),
                          child: TextField(
                            // inputFormatters: [
                            //   FilteringTextInputFormatter.deny(
                            //     RegExp("[0-9]"),
                            //   ),
                            // ],
                            controller: _cuadranteNameController,
                            onChanged: notifier.setCuadranteName,
                            decoration: InputDecoration(
                              hintText: 'Nombre del cuadrante',
                              labelText: 'Nombre del cuadrante',
                              prefixIcon: Icon(
                                Icons.edit_note_rounded,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              filled: true,
                              fillColor: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerHighest
                                  .withValues(alpha: .48),
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16.w,
                                vertical: 15.h,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(16.r),
                                ),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(16.r),
                                ),
                                borderSide: BorderSide(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .outlineVariant
                                      .withValues(alpha: .45),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(16.r),
                                ),
                                borderSide: BorderSide(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 1.4,
                                ),
                              ),
                            ),
                            maxLines: 1,
                            maxLength: 20,
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: <Widget>[
                            SizedBox(
                              width: (MediaQuery.of(context).size.width) / 2.2,
                              child: InputField(
                                label: 'Inicio',
                                hintText: state.inicialDate
                                    .toIso8601String()
                                    .substring(0, 10),
                                widget: IconButton(
                                  onPressed: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: state.inicialDate,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2050),
                                      locale: const Locale('es', 'ES'),
                                      helpText: 'Selecciona la fecha de inicio',
                                    );
                                    if (date != null) {
                                      notifier.setInicialDate(date);
                                    }
                                  },
                                  icon: Icon(
                                    Icons.calendar_today_outlined,
                                    key: state.firstTime
                                        ? tutorialController.keyButton
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 15),
                            SizedBox(
                              width: (MediaQuery.of(context).size.width) / 2.2,
                              child: InputField(
                                label: 'Fin',
                                hintText: state.endDate
                                    .toIso8601String()
                                    .substring(0, 10),
                                widget: IconButton(
                                  key: state.firstTime
                                      ? tutorialController.keyButton2
                                      : null,
                                  onPressed: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: state.endDate,
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2050),
                                      locale: const Locale('es', 'ES'),
                                      helpText: 'Selecciona la fecha de fin',
                                    );
                                    if (date != null) {
                                      notifier.setEndDate(date);
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.calendar_today_outlined,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Container(
                      margin: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 4.h),
                      padding: EdgeInsets.all(14.w),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest
                            .withValues(alpha: .42),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant
                              .withValues(alpha: .45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.repeat_rounded,
                                color: Theme.of(context).colorScheme.primary,
                                size: 20.sp,
                              ),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: Text(
                                  'Secuencia que se repite',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 6.h),
                          Text(
                            'Añade los días en el orden real de tu turno: un botón por cada día (trabajo o descanso). Al llegar al último, el calendario vuelve automáticamente al primero y repite la secuencia.',
                            style: TextStyle(
                              fontSize: 11.5.sp,
                              color: Theme.of(context).colorScheme.onSurface
                                  .withValues(alpha: .72),
                            ),
                          ),
                          if (state.list.isNotEmpty) ...[
                            SizedBox(height: 10.h),
                            Text(
                              'Patrón completo: ${state.list.map((turno) => turno.title).join('  →  ')}  →  vuelve al primero',
                              style: TextStyle(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              'Duración del ciclo: ${state.list.length} ${state.list.length == 1 ? 'día' : 'días'}',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: Theme.of(context).colorScheme.onSurface
                                    .withValues(alpha: .62),
                              ),
                            ),
                            SizedBox(height: 7.h),
                            Text(
                              'Vista previa de los primeros días',
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Wrap(
                              spacing: 5.w,
                              runSpacing: 3.h,
                              children: previewRows
                                  .map(
                                    (row) => Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(
                                        '${row.dateTime!.day}/${row.dateTime!.month} · ${row.title}',
                                        style: TextStyle(fontSize: 10.sp),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ] else ...[
                            SizedBox(height: 7.h),
                            Text(
                              'Todavía no has añadido ningún día.',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: Theme.of(context).colorScheme.onSurface
                                    .withValues(alpha: .62),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(height: 1.h),
                    Container(
                      key: state.firstTime
                          ? tutorialController.keyButton3
                          : null,
                      padding: EdgeInsets.all(8.w),
                      child: GridView.builder(
                        shrinkWrap: true,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 5,
                            ),
                        itemCount: state.list.length,
                        itemBuilder: (context, index) {
                          return Container(
                            decoration: BoxDecoration(
                              color: HexColor(state.list[index].color!),
                              border: Border.all(width: 0.8),
                              borderRadius: BorderRadius.circular(13.r),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: Theme.of(context).shadowColor
                                      .withValues(alpha: 0.08),
                                  offset: const Offset(0, 2),
                                  blurRadius: 7,
                                ),
                              ],
                            ),
                            margin: EdgeInsets.all(3.w),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Padding(
                                  padding: EdgeInsets.all(2.h),
                                  child: Text(
                                    state.list[index].title!,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          HexColor(state.list[index].color!)
                                                  .computeLuminance() >
                                              0.5
                                          ? Colors.black
                                          : Colors.white,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  child: Container(
                                    padding: EdgeInsets.only(bottom: 2.h),
                                    child: Icon(
                                      shadows: const <Shadow>[
                                        BoxShadow(
                                          color: Colors.redAccent,
                                          blurRadius: 15.0,
                                          // offset: Offset(1, 0)
                                        ),
                                        BoxShadow(
                                          blurRadius: 12.0,
                                          color: Colors.red,
                                        ),
                                      ],
                                      Icons.delete_forever,
                                      color: Theme.of(context)
                                          .textTheme
                                          .titleLarge!
                                          .color,
                                    ),
                                  ),
                                  onTap: () async {
                                    notifier.removeTurnoAt(index);
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              floatingActionButton: FloatingActionButton(
                onPressed: () async {
                  await _showTurnoPicker(context, ref);
                },
                key: state.firstTime ? tutorialController.keyButton4 : null,
                child: const Icon(Icons.add),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showTurnoPicker(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Consumer(
          builder: (context, ref, child) {
            final state = ref.watch(crearCuadranteProvider);
            final notifier = ref.read(crearCuadranteProvider.notifier);

            return Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                AlertDialog(
                  elevation: 0,
                  backgroundColor: Colors.transparent,
                  content: SingleChildScrollView(
                    child: Wrap(
                      alignment: WrapAlignment.spaceEvenly,
                      runSpacing: 15,
                      children: state.turnoType.map((turno) {
                        final color = HexColor(turno.color!);
                        return ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5.r),
                            ),
                            backgroundColor: color,
                          ),
                          onPressed: () {
                            notifier.addTurno(turno);
                          },
                          child: Container(
                            alignment: Alignment.center,
                            height: 30,
                            width: 50,
                            child: FittedBox(
                              fit: BoxFit.fill,
                              child: Text(
                                turno.description!,
                                style: TextStyle(
                                  color: color.computeLuminance() > 0.5
                                      ? Colors.black
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                GestureDetector(
                  child: Icon(
                    Icons.done,
                    color: Theme.of(context).primaryColorDark,
                    size: 30.0,
                  ),
                  onTap: () => Navigator.of(dialogContext).pop(),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void alertDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return const BeautifulAlertDialog();
      },
    );
  }

  void showAlertLoadingDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Consumer(
          builder: (context, ref, child) {
            final loading = ref.watch(crearCuadranteProvider).cuadranteLoading;

            return AlertDialog(
              title: const Text("Espera a que cargue el cuadrante"),
              content: const Text(
                "Cuando se haya cargado el cuadrante el boton se habilitara "
                "para llevarte a la pagina de calendario",
              ),
              actions: [
                TextButton(
                  onPressed: loading
                      ? null
                      : () async {
                          ProviderScope.containerOf(
                            context,
                            listen: false,
                          ).read(adsProvider.notifier).ensureHomeBanner();
                          context.go('/home');
                        },
                  child: loading
                      ? const SizedBox(
                          height: 25,
                          width: 25,
                          child: CircularProgressIndicator(),
                        )
                      : const Text('Calendario'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
