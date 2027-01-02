import 'package:material_ui/material_ui.dart';

import '../modules/home/utils/edit_guard.dart';
import 'calendar_page.dart';

class EditorGuard extends StatefulWidget {
  const EditorGuard({
    super.key,
    required this.child,
    required this.dirty,
    this.busy = false,
    this.onClosed,
  });
  final Widget child;
  final bool dirty, busy;
  final VoidCallback? onClosed;
  @override
  State<EditorGuard> createState() => _EditorGuardState();
}

class _EditorGuardState extends State<EditorGuard> {
  bool asking = false;
  @override
  void initState() {
    super.initState();
    calendarEditing(true);
  }

  @override
  void dispose() {
    calendarEditing(false);
    super.dispose();
  }

  Future<void> handle(bool popped, Object? result) async {
    if (popped) {
      widget.onClosed?.call();
      return;
    }
    if (asking || widget.busy || !widget.dirty) return;
    asking = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => CalendarPage(
        child: AlertDialog(
          title: const Text('¿Descartar los cambios?'),
          scrollable: true,
          content: const Text('Los cambios que no hayas guardado se perderán.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Seguir editando'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Descartar'),
            ),
          ],
        ),
      ),
    );
    asking = false;
    if (discard == true &&
        mounted &&
        !widget.busy &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !widget.busy && !widget.dirty,
    onPopInvokedWithResult: handle,
    child: widget.child,
  );
}
