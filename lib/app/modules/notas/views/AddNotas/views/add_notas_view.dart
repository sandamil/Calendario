import '../../widgets/note_editor_view.dart';

import 'package:calendario2/app/controllers/tutorial_provider.dart';
import 'package:calendario2/app/modules/notas/providers/add_nota_provider.dart';
import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class AddNotasView extends ConsumerStatefulWidget {
  const AddNotasView({super.key, this.routeArguments});

  final Object? routeArguments;

  @override
  ConsumerState<AddNotasView> createState() => _AddNotasViewState();
}

class _AddNotasViewState extends ConsumerState<AddNotasView> {
  bool _tutorialStartScheduled = false;

  @override
  void initState() {
    super.initState();

    final arguments = widget.routeArguments;

    if (arguments is DateTime) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(addNotaProvider.notifier).setInitialDate(arguments);
        }
      });
    } else if (arguments is int) {
      final date = DateTime.fromMillisecondsSinceEpoch(arguments);

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(addNotaProvider.notifier).setInitialDate(date);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final notaState = ref.watch(addNotaProvider);
    final notaNotifier = ref.read(addNotaProvider.notifier);

    final tutorialController = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(tutorialControllerProvider);

    if (!_tutorialStartScheduled && MySharedPref.getTutoAddTaskFirst()) {
      _tutorialStartScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        notaNotifier.setFirstTime(true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          tutorialController.firstInstall(
            'taskAdd',
            context: context,
            onFinished: () {
              if (mounted) notaNotifier.setFirstTime(false);
            },
          );
        });
      });
    }

    return NoteEditorView(
      draft: notaState,
      fields: notaNotifier,
      keys: notaState.firstTime ? tutorialController : null,
      onDiscard: notaNotifier.resetForm,
      onHelp: () {
        notaNotifier.setFirstTime(true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          tutorialController.showTutorial(
            context,
            'taskAdd',
            onFinished: () {
              if (mounted) notaNotifier.setFirstTime(false);
            },
          );
        });
      },
      save: () async {
        try {
          final saved = await notaNotifier.saveNota(id: notaState.idGenerated);

          if (!mounted || !context.mounted) return;

          if (saved) {
            context.go('/notas');
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'No se ha podido guardar la nota. '
                  'Prueba de nuevo.',
                ),
              ),
            );
          }
        } catch (error) {
          if (!mounted || !context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al guardar la nota: $error')),
          );
        }
      },
    );
  }
}
