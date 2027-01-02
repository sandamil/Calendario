import 'package:calendario2/app/components/calendar_page.dart';
import 'package:calendario2/app/modules/ajustes/providers/ajustes_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BackupScreen extends ConsumerWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(ajustesProvider.notifier);
    return CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          title: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Copia de seguridad'),
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  CalendarCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const ListTile(
                          leading: CalendarMark(Icons.backup_outlined),
                          title: Text('Copia completa'),
                          subtitle: Text(
                            'Guarda el calendario, los cuadrantes, los tipos de turno, el tema y las notas en un archivo JSON.',
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'Guarda el archivo en un lugar seguro. Contiene información personal.',
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: FilledButton.icon(
                            onPressed: () =>
                                notifier.backupCompleteJson(context),
                            icon: const Icon(Icons.file_download_outlined),
                            label: const Text('Guardar copia JSON'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  CalendarCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const ListTile(
                          leading: CalendarMark(
                            Icons.settings_backup_restore_rounded,
                          ),
                          title: Text('Restaurar datos'),
                          subtitle: Text(
                            'Los datos del archivo sustituirán a los actuales. Guarda primero una copia de este dispositivo.',
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                notifier.restoreCompleteJson(context),
                            icon: const Icon(Icons.folder_open_outlined),
                            label: const Text('Restaurar copia JSON'),
                          ),
                        ),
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
