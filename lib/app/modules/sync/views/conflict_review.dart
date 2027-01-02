import 'package:material_ui/material_ui.dart';

import '../../../components/calendar_page.dart';
import '../services/sync_merge_engine.dart';

typedef ConflictChoices = Map<String, SyncConflictResolution>;

class ConflictReview extends StatefulWidget {
  const ConflictReview({super.key, required this.ids, required this.details});
  final List<String> ids;
  final Map<String, String> details;
  @override
  State<ConflictReview> createState() => _Review();
}

class _Review extends State<ConflictReview> {
  final choices = <String, SyncConflictResolution>{};
  @override
  Widget build(BuildContext context) => CalendarPage(
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Revisar cambios'),
        leading: IconButton(
          tooltip: 'Decidir más tarde',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Text(
                'Elige qué copia conservar en cada caso. Los cambios sin elegir quedarán pendientes.',
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: widget.ids.length,
                itemBuilder: (context, index) {
                  final id = widget.ids[index];
                  return CalendarCard(
                    key: ValueKey(id),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cambio ${index + 1} de ${widget.ids.length}',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.details[id] ?? 'Revisar este cambio',
                            style: const TextStyle(height: 1.55),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final option in [
                                SyncConflictResolution.keepThisDevice,
                                SyncConflictResolution.useSharedCopy,
                              ])
                                ChoiceChip(
                                  label: Text(
                                    option ==
                                            SyncConflictResolution
                                                .keepThisDevice
                                        ? 'Este dispositivo'
                                        : 'Compartido',
                                  ),
                                  selected: choices[id] == option,
                                  onSelected: (selected) => setState(() {
                                    if (selected) {
                                      choices[id] = option;
                                    } else {
                                      choices.remove(id);
                                    }
                                  }),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton.icon(
                onPressed: choices.isEmpty
                    ? null
                    : () => Navigator.pop(
                        context,
                        Map<String, SyncConflictResolution>.of(choices),
                      ),
                icon: const Icon(Icons.check),
                label: Text('Aplicar selección (${choices.length})'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
