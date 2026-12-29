import 'note_actions_view.dart';

import 'package:calendario2/app/data/platform_files.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

import 'package:calendario2/app/controllers/tutorial_provider.dart';
import 'package:calendario2/app/controllers/ads_provider.dart';
import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/notas/services/ics_service.dart';
import 'package:calendario2/app/modules/notas/views/widgets/important_indicator_text_view.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:calendario2/config/theme/my_fonts.dart';
import 'package:calendario2/config/util/app_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'widgets/button_row_view.dart';
import 'widgets/category_filter_row.dart';
import 'widgets/task_card.dart';

class NotasListView extends ConsumerStatefulWidget {
  const NotasListView({super.key});

  @override
  ConsumerState<NotasListView> createState() => _NotasListViewState();
}

class _NotasListViewState extends ConsumerState<NotasListView> {
  bool _tutorialStartScheduled = false;

  @override
  void initState() {
    super.initState();

    Future.microtask(() async {
      await ref.read(notasListProvider.notifier).reload();
    });
  }

  void _openNote(Task note) {
    context.push('/notas-view', extra: {'id': note.id!, 'noteData': note});
  }

  Future<void> _exportIcs({bool reminders = false}) async {
    final notas = ref.read(notasListProvider).notas;
    if (notas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No tienes notas para exportar')),
      );
      return;
    }
    final bytes = Uint8List.fromList(
      utf8.encode(IcsService.exportTasks(notas, includeReminders: reminders)),
    );
    await PlatformFiles.share(
      bytes,
      name: 'calendario_notas.ics',
      mimeType: 'text/calendar',

      text: 'Mis notas de Calendario',
    );
  }

  Future<void> _importIcs() async {
    final bytes = await PlatformFiles.pickCalendar();
    if (bytes == null || !mounted) return;
    final warnings = <String>[];
    final tasks = IcsService.importTasks(
      utf8.decode(bytes, allowMalformed: true),
      warnings: warnings,
    );
    if (tasks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se encontró ningún evento en el fichero'),
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Importar ${tasks.length} eventos'),
        content: SizedBox(
          width: 380,
          height: 340,
          child: ListView.builder(
            itemCount: tasks.length + 1,
            itemBuilder: (_, index) {
              if (index == 0) {
                return Text(
                  [
                    ...warnings.toSet(),
                    'Las series se repetirán según la hora local del dispositivo.',
                  ].join('\n'),
                );
              }
              final t = tasks[index - 1];
              final dt = DateTime.fromMillisecondsSinceEpoch(
                t.startTimeMilliseconds!,
              );
              return ListTile(
                title: Text(t.title ?? ''),
                subtitle: Text(
                  '${dt.day}/${dt.month}/${dt.year} · ${TimeOfDay.fromDateTime(dt).format(ctx)}${t.recurrence.isEmpty ? "" : " · Recurrente"}',
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    for (final task in tasks) {
      await NotasDB.instance.insertNotas(task);
    }
    await ref.read(notasListProvider.notifier).reload();
    await ref.read(notasProvider.notifier).reload();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Importadas ${tasks.length} notas')));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notasListProvider);
    final notifier = ref.read(notasListProvider.notifier);

    final tutorialController = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(tutorialControllerProvider);

    if (!_tutorialStartScheduled && MySharedPref.getTutoTaskFirst()) {
      _tutorialStartScheduled = true;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        notifier.setTutorialVisible(true);

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;

          tutorialController.firstInstall(
            'task',
            context: context,
            onFinished: () {
              if (mounted) {
                notifier.setTutorialVisible(false);
              }
            },
          );
        });
      });
    }

    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    return PopScope(
      canPop: !isAndroid,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        if (isAndroid) {
          ProviderScope.containerOf(
            context,
            listen: false,
          ).read(adsProvider.notifier).ensureHomeBanner();
          context.go('/home');
        }
      },
      child: Scaffold(
        appBar: AppBar(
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
          centerTitle: false,
          elevation: 0,
          toolbarHeight: 58.h,
          titleSpacing: 2.w,
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          title: Text(
            'Notas',
            style: CustomTextStyle.appBarTitle(context: context),
            overflow: TextOverflow.clip,
            softWrap: false,
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: 'Más opciones',
              onSelected: (value) {
                if (value == 'batch' || value == 'bin') {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => NoteActionsView(
                        notes: state.notasFiltradas,
                        trash: value == 'bin',
                      ),
                    ),
                  );
                } else if (value == 'import') {
                  _importIcs();
                } else if (value == 'reminders') {
                  _exportIcs(reminders: true);
                } else if (value == 'export') {
                  _exportIcs();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'batch',
                  child: Text('Editar varias notas'),
                ),
                PopupMenuItem(value: 'bin', child: Text('Papelera')),
                PopupMenuItem(
                  value: 'reminders',
                  child: Text('Exportar .ics con avisos'),
                ),
                PopupMenuItem(
                  value: 'import',
                  child: Row(
                    children: [
                      Icon(Icons.file_download_outlined),
                      SizedBox(width: 10),
                      Text('Importar .ics'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'export',
                  child: Row(
                    children: [
                      Icon(Icons.file_upload_outlined),
                      SizedBox(width: 10),
                      Text('Exportar .ics'),
                    ],
                  ),
                ),
              ],
            ),
            IconButton(
              key: state.tutorialVisible
                  ? tutorialController.keyNotasListAyuda
                  : widget.key,
              icon: const AppIcon(AppIcons.informacion, color: Colors.green),
              tooltip: '',
              onPressed: () {
                notifier.setTutorialVisible(true);
                tutorialController.showTutorial(
                  context,
                  'task',
                  onFinished: () {
                    if (mounted) {
                      notifier.setTutorialVisible(false);
                    }
                  },
                );
              },
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18.r),
          ),
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          onPressed: () => context.push('/add-notas'),
          label: Text(
            'Añade Nota'.toUpperCase(),
            key: state.tutorialVisible
                ? tutorialController.keyButton10
                : widget.key,
          ),
          icon: const Icon(Icons.add),
        ),
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: EdgeInsets.only(top: 4.h),
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          child: SingleChildScrollView(
            child: Column(
              children: [
                const ButtonRowView(),
                const CategoryFilterRow(),
                const ImportantIndicatorTextView(),
                SizedBox(height: 6.h),
                if (state.notas.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: 48.h,
                      horizontal: 18.w,
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 68.w,
                          height: 68.w,
                          decoration: BoxDecoration(
                            color: primaryColor.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(22.r),
                          ),
                          child: Icon(
                            Icons.sticky_note_2_outlined,
                            color: primaryColor,
                            size: 34.sp,
                          ),
                        ),
                        SizedBox(height: 14.h),
                        Text(
                          'Aún no tienes notas',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w800,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          'Crea una nota para no olvidar nada importante.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Theme.of(context).colorScheme.onSurface
                                .withValues(alpha: .62),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...state.notasFiltradas.map(
                    (nota) => TaskCard(
                      noteData: nota,
                      onTapAction: _openNote,
                      routeToNotas: true,
                    ),
                  ),
                SizedBox(height: 100.h),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
