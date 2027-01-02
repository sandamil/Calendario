import '../../widgets/note_editor_view.dart';
import '../../note_actions_view.dart';

import 'package:calendario2/app/modules/notas/providers/edit_nota_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class EditNotasView extends ConsumerStatefulWidget {
  const EditNotasView({super.key, this.routeArguments});

  final Object? routeArguments;

  @override
  ConsumerState<EditNotasView> createState() => _EditNotasViewState();
}

class _EditNotasViewState extends ConsumerState<EditNotasView> {
  bool _loadStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadStarted) return;
    _loadStarted = true;

    final args = widget.routeArguments;
    int? id;
    if (args is Map) {
      final value = args['id'];
      if (value is int) id = value;
      if (value is String) id = int.tryParse(value);
    } else if (args is int) {
      id = args;
    }

    if (id == null) {
      _failed = true;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await ref.read(editNotaProvider.notifier).load(id!);
      } catch (_) {
        if (mounted) setState(() => _failed = true);
        return;
      }
      if (mounted) setState(() => _ready = true);
    });
  }

  bool _ready = false, _failed = false;
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editNotaProvider);
    final notifier = ref.read(editNotaProvider.notifier);
    final note = state.currentNote;
    if (!_ready || note == null || state.loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Editar nota')),
        body: Center(
          child: _failed
              ? const Text('No se ha podido cargar la nota.')
              : const CircularProgressIndicator(),
        ),
      );
    }
    return NoteEditorView(
      draft: state,
      fields: notifier,
      save: () async {
        try {
          final changes = await notifier.editNote(note);
          if (!context.mounted) return;
          final messenger = ScaffoldMessenger.of(context);
          context.go('/notas');
          offerUndo(messenger, changes);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'No se pudo confirmar la edición. Revisa la nota antes de reintentar.',
                ),
              ),
            );
          }
        }
      },
    );
  }
}
