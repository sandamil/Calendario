import 'package:calendario2/app/components/calendar_page.dart';

import 'dart:convert';
import 'dart:typed_data';

import 'package:calendario2/app/data/platform_files.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/local/note_actions.dart';
import '../../../data/local/task_database.dart';
import '../../../data/model/task_model.dart';
import '../../sync/services/sync_events.dart';
import '../providers/notas_list_provider.dart';

void offerUndo(ScaffoldMessengerState messenger, List<NoteChange> changes) {
  if (changes.isEmpty || !messenger.mounted) return;
  final owner = noteBinOwner();
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        changes.length == 1
            ? 'Nota guardada'
            : '${changes.length} notas actualizadas',
      ),
      duration: const Duration(seconds: 8),
      action: SnackBarAction(
        label: 'Deshacer',
        onPressed: () async {
          try {
            if (owner != noteBinOwner()) throw StateError('Sesión cambiada');
            await NotasDB.instance.undoNotes(changes);
            SyncEvents.instance.notify();
            if (messenger.mounted) {
              messenger.showSnackBar(
                const SnackBar(
                  content: CalendarEntrance(child: Text('Cambios deshechos')),
                ),
              );
            }
          } catch (_) {
            if (messenger.mounted) {
              messenger.showSnackBar(
                const SnackBar(
                  content: Text(
                    'No se pudo deshacer. Revisa si las notas han cambiado.',
                  ),
                ),
              );
            }
          }
        },
      ),
    ),
  );
}

class NoteActionsView extends StatefulWidget {
  const NoteActionsView({super.key, required this.notes, this.trash = false});
  final List<Task> notes;
  final bool trash;
  @override
  State<NoteActionsView> createState() => _NoteActionsViewState();
}

enum _Bulk {
  complete('Marcar como hechas'),
  open('Marcar como pendientes'),
  star('Destacar'),
  unstar('Quitar destacado');

  const _Bulk(this.label);
  final String label;
}

class _NoteActionsViewState extends State<NoteActionsView> {
  final selected = <int>{};
  final owner = noteBinOwner();
  final db = NotasDB.instance;
  bool busy = false;
  late Future<List<BinItem>> entries = db.binItems(owner);
  _Bulk action = _Bulk.complete;

  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (owner != noteBinOwner()) throw StateError('Sesión cambiada');
      await work();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se aplicaron los cambios. Vuelve a abrir la lista.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> apply() async {
    final notes = widget.notes.where((n) => selected.contains(n.id)).toList();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(action.label),
        scrollable: true,
        content: Text(
          [
            'Se modificarán ${notes.length} notas. En las recurrentes se modifica toda la serie.',
            for (final n in notes) '• ${n.title ?? "Nota"}',
          ].join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await run(() async {
      final changes = await db.editBatch(
        notes,
        completed: switch (action) {
          _Bulk.complete => true,
          _Bulk.open => false,
          _ => null,
        },
        important: switch (action) {
          _Bulk.star => true,
          _Bulk.unstar => false,
          _ => null,
        },
      );
      SyncEvents.instance.notify();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      offerUndo(messenger, changes);
    });
  }

  Widget bin() => FutureBuilder<List<BinItem>>(
    future: entries,
    builder: (context, state) {
      if (state.hasError) {
        return const Center(child: Text('No se pudo abrir la papelera.'));
      }
      if (!state.hasData) {
        return const CalendarLoading('Abriendo papelera…');
      }
      final list = state.requireData;
      if (list.isEmpty) {
        return const Center(child: Text('La papelera está vacía.'));
      }
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: list.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(
                    'Solo en este dispositivo. El JSON de la papelera es para consulta y contiene datos personales. Las notas se restauran como copias locales, sin compartirlas ni vincularlas al calendario del sistema. Los avisos futuros se reactivan en Android.',
                  ),
                ),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => run(() async {
                              final bytes = Uint8List.fromList(
                                utf8.encode(await db.exportBin(owner)),
                              );
                              if (!mounted || owner != noteBinOwner()) return;
                              await PlatformFiles.saveJson(
                                dialogTitle: 'Guardar papelera local',
                                fileName:
                                    'papelera_${DateTime.now().millisecondsSinceEpoch}.json',
                                bytes: bytes,
                                mimeType: 'application/json',
                              );
                            }),
                      child: const Text('Exportar JSON'),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  scrollable: true,
                                  title: const Text('¿Vaciar la papelera?'),
                                  content: Text(
                                    'Se eliminarán definitivamente ${list.length} copias locales. No se puede deshacer.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Cancelar'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text(
                                        'Eliminar definitivamente',
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              if (ok != true || !mounted) return;
                              await run(() async {
                                await db.purgeBin(owner, [
                                  for (final item in list) item.token,
                                ]);
                                if (mounted) {
                                  setState(() => entries = db.binItems(owner));
                                }
                              });
                            },
                      child: const Text('Vaciar papelera'),
                    ),
                  ],
                ),
              ],
            );
          }
          final item = list[index - 1];
          return CalendarEntrance(
            key: ValueKey(item.token),
            child: CalendarCard(
              child: ListTile(
                leading: const CalendarMark(Icons.delete_outline),
                title: Text(item.title),
                subtitle: Text(
                  MaterialLocalizations.of(context).formatMediumDate(
                    DateTime.fromMillisecondsSinceEpoch(item.removed),
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Restaurar copia',
                  icon: const Icon(Icons.restore),
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          await db.restoreLocal(item.token, owner);
                          SyncEvents.instance.notify();
                          if (!mounted) return;
                          setState(() => entries = db.binItems(owner));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: CalendarEntrance(
                                child: Text('Copia local restaurada'),
                              ),
                            ),
                          );
                        }),
                ),
              ),
            ),
          );
        },
      );
    },
  );
  @override
  Widget build(BuildContext context) => CalendarPage(
    child: Scaffold(
      appBar: AppBar(title: Text(widget.trash ? 'Papelera' : 'Editar varias')),
      body: SafeArea(
        child: widget.trash
            ? bin()
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        '${selected.length} de ${widget.notes.length} seleccionadas',
                        style: CalendarSurfaces.title(
                          Theme.of(context).colorScheme.onSurface,
                          15,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: DropdownButton<_Bulk>(
                      icon: const Icon(Icons.unfold_more),
                      isExpanded: true,
                      itemHeight: null,
                      value: action,
                      items: [
                        for (final v in _Bulk.values)
                          DropdownMenuItem(value: v, child: Text(v.label)),
                      ],
                      onChanged: busy
                          ? null
                          : (v) => setState(() => action = v!),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(14),
                      itemCount: widget.notes.length,
                      itemBuilder: (context, i) {
                        final n = widget.notes[i];
                        return CalendarCard(
                          child: CheckboxListTile(
                            controlAffinity: ListTileControlAffinity.leading,
                            selected: selected.contains(n.id),
                            value: selected.contains(n.id),
                            title: Text(n.title ?? 'Nota'),
                            subtitle: n.startTimeMilliseconds == null
                                ? null
                                : Text(
                                    MaterialLocalizations.of(context)
                                        .formatMediumDate(
                                          DateTime.fromMillisecondsSinceEpoch(
                                            n.startTimeMilliseconds!,
                                          ),
                                        ),
                                  ),
                            onChanged: busy || n.id == null
                                ? null
                                : (checked) => setState(() {
                                    if (checked == true) {
                                      selected.add(n.id!);
                                    } else {
                                      selected.remove(n.id);
                                    }
                                  }),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton(
                      onPressed: busy || selected.isEmpty ? null : apply,
                      child: Text('Revisar selección (${selected.length})'),
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}
