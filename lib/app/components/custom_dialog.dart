import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/config/util/date_utils.dart';
import 'package:material_ui/material_ui.dart';

import 'ad_banner_slot.dart';

class MyCustomDialog {
  static void myConfirmDialogBody({
    required BuildContext context,
    required String title,
    required String desc,
    String btnCancelText = 'No',
    String btnOkText = 'Sí',

    required VoidCallback onTapOK,
    required VoidCallback onTapCancel,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: Icon(
          Icons.logout_rounded,
          color: Theme.of(ctx).colorScheme.primary,
        ),
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Text(desc), const AdBannerSlot()],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => onTapCancel(),
            child: Text(btnCancelText),
          ),
          FilledButton(onPressed: () => onTapOK(), child: Text(btnOkText)),
        ],
      ),
    );
  }

  static void alertaInfo(String msj, {required BuildContext context}) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: Icon(
          Icons.info_outline_rounded,
          color: Theme.of(ctx).colorScheme.primary,
        ),
        title: const Text('Información'),
        content: Text(msj),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  static void alertaError(String msj, {required BuildContext context}) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: Icon(
          Icons.error_outline_rounded,
          color: Theme.of(ctx).colorScheme.error,
        ),
        title: const Text('Error'),
        content: Text(msj),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  static void showPopUpInfo({
    required BuildContext context,
    String? title,
    String? description,
    String? labelButton,
    Function()? onPress,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: Icon(
          Icons.info_outline_rounded,
          color: Theme.of(ctx).colorScheme.primary,
        ),
        title: Text(title ?? 'Información'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Text(description ?? ''), const AdBannerSlot()],
        ),
        actions: [
          FilledButton(
            onPressed: onPress ?? () => Navigator.pop(ctx),
            child: Text(labelButton ?? 'Entendido'),
          ),
        ],
      ),
    );
  }

  static void mostrarTask(Task nota, BuildContext context) {
    final start = nota.startTimeMilliseconds;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: Icon(
          Icons.sticky_note_2_outlined,
          color: Theme.of(ctx).colorScheme.primary,
        ),
        title: Text(nota.title ?? 'Nota'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (start != null)
              Text(
                '${DateTime.fromMillisecondsSinceEpoch(start).formatDateYMMMd} · ${DateTime.fromMillisecondsSinceEpoch(start).formatDateTime24H} h',
                style: TextStyle(
                  color: Theme.of(ctx).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (nota.notes?.isNotEmpty == true)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(nota.notes!),
              ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}
