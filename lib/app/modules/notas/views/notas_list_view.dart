import 'package:calendario2/app/components/calendar_menu.dart';

import '../../../components/calendar_cards.dart';
import '../../../../config/theme/calendar_surfaces.dart';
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

import '../../migration/wizard.dart';

import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:calendario2/app/modules/notas/services/ics_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'widgets/button_row_view.dart';
import 'widgets/category_filter_row.dart';
import 'widgets/task_card.dart';

class NotasListView extends ConsumerStatefulWidget {
  const NotasListView({super.key});

  @override
  ConsumerState<NotasListView> createState() => _NotasListViewState();
}

class _NotasListViewState extends ConsumerState<NotasListView> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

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
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MigrationWizard()));
    if (!mounted) return;
    await ref.read(notasListProvider.notifier).reload();
    if (mounted) await ref.read(notasProvider.notifier).reload();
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

    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = Theme.of(context).colorScheme.onSurface;
    final bg = CalendarSurfaces.background(dark);
    final accent = CalendarSurfaces.accent(dark);

    final notes = state.notasFiltradas;
    final firstDone = notes.indexWhere((note) => note.isCompleted);
    final pending = firstDone < 0 ? notes.length : firstDone;
    final filtered =
        state.busqueda.isNotEmpty ||
        state.soloImportantes ||
        state.categoriaFiltro != null;
    Widget heading(String label, int count) => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: CalendarSurfaces.title(ink.withValues(alpha: .76), 15),
              ),
            ),
            Text('$count', style: CalendarSurfaces.title(accent, 15)),
          ],
        ),
      ),
    );
    Widget cards(int offset, int count) => SliverList.builder(
      itemCount: count,
      itemBuilder: (_, index) {
        final note = notes[index + offset];
        return TaskCard(
          key: ValueKey(note.id),
          noteData: note,
          onTapAction: _openNote,
          routeToNotas: true,
        );
      },
    );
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
        backgroundColor: bg,
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Inicio',
            icon: const Icon(Icons.home_outlined),
            onPressed: () {
              ProviderScope.containerOf(
                context,
                listen: false,
              ).read(adsProvider.notifier).ensureHomeBanner();
              context.go('/home');
            },
          ),
          centerTitle: true,
          scrolledUnderElevation: 0,
          backgroundColor: bg,
          title: Text('Notas', style: CalendarSurfaces.title(ink)),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded),
              color: CalendarSurfaces.panel(dark),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              position: PopupMenuPosition.under,
              tooltip: 'Más opciones',
              onSelected: (value) {
                if (value == 'batch' || value == 'bin') {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          NoteActionsView(notes: notes, trash: value == 'bin'),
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
              itemBuilder: (_) => [
                calendarOption(
                  'batch',
                  'Editar varias notas',
                  Icons.checklist_rounded,
                ),
                calendarOption('bin', 'Papelera', Icons.delete_outline_rounded),
                PopupMenuDivider(
                  height: 9,
                  indent: 14,
                  endIndent: 14,
                  thickness: 1,
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: .12),
                ),
                calendarOption(
                  'import',
                  'Importar .ics, ZIP o Google',
                  Icons.file_download_outlined,
                ),
                calendarOption(
                  'export',
                  'Exportar .ics',
                  Icons.file_upload_outlined,
                ),
                calendarOption(
                  'reminders',
                  'Exportar .ics con avisos',
                  Icons.notifications_active_outlined,
                ),
              ],
            ),
            IconButton(
              key: state.tutorialVisible
                  ? tutorialController.keyNotasListAyuda
                  : null,
              icon: Icon(Icons.help_outline_rounded, color: accent),
              tooltip: 'Ayuda',
              onPressed: () async {
                FocusScope.of(context).unfocus();
                if (_scroll.hasClients) _scroll.jumpTo(0);
                notifier.setTutorialVisible(true);
                await WidgetsBinding.instance.endOfFrame;
                if (!context.mounted) return;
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
          key: state.tutorialVisible ? tutorialController.keyButton10 : null,
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
          backgroundColor: accent,
          foregroundColor: dark
              ? CalendarSurfaces.darkBackground
              : Colors.white,
          onPressed: () => context.push('/add-notas'),
          label: const Text('Añadir nota'),
          icon: const Icon(Icons.add),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: CustomScrollView(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        const SliverToBoxAdapter(
                          child: Column(
                            children: [ButtonRowView(), CategoryFilterRow()],
                          ),
                        ),
                        if (filtered)
                          SliverToBoxAdapter(
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  state.soloImportantes
                                      ? 'Solo importantes'
                                      : 'Filtros activos',
                                  style: CalendarSurfaces.title(ink, 14),
                                ),
                                TextButton(
                                  onPressed: () {
                                    FocusScope.of(context).unfocus();
                                    notifier.limpiarFiltros();
                                  },
                                  child: const Text('Limpiar filtros'),
                                ),
                              ],
                            ),
                          ),
                        if (notes.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 18),
                              child: CalendarCard(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    children: [
                                      CalendarMark(
                                        filtered
                                            ? Icons.search_off_rounded
                                            : Icons.sticky_note_2_outlined,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        filtered
                                            ? 'Sin resultados'
                                            : 'Aún no tienes notas',
                                        textAlign: TextAlign.center,
                                        style: CalendarSurfaces.title(ink, 17),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        filtered
                                            ? 'Prueba con otro título o limpia los filtros.'
                                            : 'Pulsa Añadir nota para crear la primera.',
                                        textAlign: TextAlign.center,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (pending > 0) ...[
                          heading('Pendientes', pending),
                          cards(0, pending),
                        ],
                        if (firstDone >= 0) ...[
                          heading('Completadas', notes.length - pending),
                          cards(pending, notes.length - pending),
                        ],
                      ],
                    ),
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
