import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../config/theme/calendar_surfaces.dart';
import '../../../controllers/ads_provider.dart';
import '../../../data/model/cuadrante_day.dart';
import '../../home/providers/calendar_providers.dart';
import '../../roster/wizard.dart';
import '../../sync/services/sync_events.dart';
import '../providers/crear_cuadrante_provider.dart';

typedef _Kind = ({String code, String name, String hours, Color color});

_Kind _kind(CuadranteDay day) {
  final hex = (day.color ?? '').trim().replaceFirst('#', '');
  final raw = int.tryParse(hex.length == 6 ? 'ff$hex' : hex, radix: 16);
  final code = day.title?.trim().toUpperCase() ?? '';
  return (
    code: code.isEmpty ? '–' : code,
    name: day.description?.trim() ?? '',
    hours: [
      day.startHour,
      day.endHour,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' – '),
    color: Color(raw ?? 0xff607d8b),
  );
}

class RosterSummary {
  RosterSummary(this.name);
  final String name;
  final counts = <_Kind, int>{};
  final sample = <_Kind>[];
  int total = 0;
  DateTime? first, last;
  bool get manual => name == 'Turnos sueltos';
  void _add(CuadranteDay day) {
    final kind = _kind(day);
    counts[kind] = (counts[kind] ?? 0) + 1;
    if (sample.length < 8) sample.add(kind);
    first ??= day.dateTime;
    last = day.dateTime ?? last;
    total++;
  }

  static List<RosterSummary> group(List<CuadranteDay> entries) {
    final sorted = entries.toList()
      ..sort((a, b) {
        final byDate = (a.dateTime?.millisecondsSinceEpoch ?? 0).compareTo(
          b.dateTime?.millisecondsSinceEpoch ?? 0,
        );
        if (byDate != 0) return byDate;
        return (a.startHour ?? '').compareTo(b.startHour ?? '');
      });
    final groups = <String, RosterSummary>{};
    for (final day in sorted) {
      final name = day.cuadranteName;
      if (name != null) {
        groups.putIfAbsent(name, () => RosterSummary(name))._add(day);
      }
    }
    final ordered = groups.values.toList()
      ..sort((a, b) {
        if (a.manual != b.manual) return a.manual ? 1 : -1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return ordered;
  }

  String get dates {
    const months = [
      'ene',
      'feb',
      'mar',
      'abr',
      'may',
      'jun',
      'jul',
      'ago',
      'sep',
      'oct',
      'nov',
      'dic',
    ];
    final a = first, b = last;
    if (a == null || b == null) return 'Sin fecha';
    String date(DateTime d) => '${d.day} ${months[d.month - 1]}';
    if (DateUtils.isSameDay(a, b)) return '${date(a)} ${a.year}';
    return '${date(a)}${a.year == b.year ? "" : " ${a.year}"} – ${date(b)} ${b.year}';
  }
}

final rosterSummariesProvider = FutureProvider.autoDispose<List<RosterSummary>>(
  (ref) async {
    final sub = SyncEvents.instance.changes.listen((_) => ref.invalidateSelf());
    ref.onDispose(sub.cancel);
    final days = await ref.watch(rosterDatabase).getCuadranteList();
    return RosterSummary.group(days);
  },
);

class CrearCuadranteView extends ConsumerStatefulWidget {
  const CrearCuadranteView({super.key});
  @override
  ConsumerState<CrearCuadranteView> createState() => _Rosters();
}

enum _Action { create, scan, removeAll, edit, remove }

class _Rosters extends ConsumerState<CrearCuadranteView> {
  bool busy = false;
  String? expanded;
  void home() {
    ref.read(adsProvider.notifier).ensureHomeBanner();
    context.go('/home');
  }

  Future<void> run(_Action action, [RosterSummary? item]) async {
    if (busy) return;
    final all = action == _Action.removeAll;
    if (all || action == _Action.remove) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            all
                ? '¿Eliminar todos los cuadrantes?'
                : '¿Eliminar «${item!.name}»?',
          ),
          content: Text(
            all
                ? 'Se borrarán todos los cuadrantes y los turnos añadidos a mano. Esta acción no se puede deshacer.'
                : 'Se eliminarán los turnos de este grupo (${item!.total}). Los demás cuadrantes se conservarán. Esta acción no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                all ? 'Eliminar todos' : 'Eliminar',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (!mounted || ok != true || busy) return;
    }
    setState(() => busy = true);
    try {
      if (action == _Action.scan) {
        await openRoster(context);
      } else {
        final notifier = ref.read(crearCuadranteProvider.notifier);
        await notifier.ensureReady();
        if (!mounted) return;
        switch (action) {
          case _Action.create:
            notifier.resetForCreate();
            await context.push<void>('/add-cuadrante');
          case _Action.edit:
            final found = await notifier.prepareEdit(item!.name);
            if (!mounted) return;
            if (found) {
              await context.push<void>('/add-cuadrante');
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'No se encontraron datos para editar este cuadrante.',
                  ),
                ),
              );
            }
          case _Action.remove:
            await notifier.deleteCuadrante(item!.name);
          case _Action.removeAll:
            await notifier.deleteAllCuadrante();
          case _Action.scan:
            break;
        }
      }
      if (!mounted) return;
      if (all || item?.name == expanded) expanded = null;
      ref.invalidate(rosterSummariesProvider);
      await ref.read(cuadranteMapProvider.notifier).reload();
    } catch (_) {
      if (mounted) {
        ref.invalidate(rosterSummariesProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo completar la operación. Revisa los cuadrantes antes de repetirla.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _actions(Color ink, Color accent, bool dark) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      sliver: SliverToBoxAdapter(
        child: Material(
          color: CalendarSurfaces.panel(dark),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (action, icon, title, subtitle) in [
                (
                  _Action.create,
                  Icons.add_rounded,
                  'Crear cuadrante',
                  'Define las fechas y la rotación',
                ),
                (
                  _Action.scan,
                  Icons.document_scanner_outlined,
                  'Reconocer cuadrante',
                  'Foto, PDF, Excel o plantilla',
                ),
              ]) ...[
                if (action == _Action.scan) CalendarSurfaces.divider(ink),
                ListTile(
                  enabled: !busy,
                  onTap: () => run(action),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 2,
                  ),
                  horizontalTitleGap: 12,
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: .11),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: accent, size: 23),
                  ),
                  title: Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  subtitle: Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: ink.withValues(alpha: .68),
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: ink.withValues(alpha: .55),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _details(RosterSummary item, Color ink, Color accent) {
    return Column(
      children: [
        CalendarSurfaces.divider(ink),
        for (final entry in item.counts.entries)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: [
                _Badge(entry.key),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.key.name.isEmpty
                            ? entry.key.code
                            : entry.key.name,
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      if (entry.key.hours.isNotEmpty)
                        Text(
                          entry.key.hours,
                          style: TextStyle(
                            fontSize: 13,
                            color: ink.withValues(alpha: .70),
                          ),
                        ),
                    ],
                  ),
                ),
                Text('${entry.value}', style: CalendarSurfaces.title(ink, 15)),
              ],
            ),
          ),
        TextButton.icon(
          onPressed: busy ? null : () => run(_Action.edit, item),
          icon: Icon(Icons.edit_outlined, color: accent, size: 19),
          label: Text(
            'Editar cuadrante',
            style: TextStyle(color: accent, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _card(RosterSummary item, int index) {
    final theme = Theme.of(context), dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface,
        accent = CalendarSurfaces.accent(dark);
    final motion = CalendarSurfaces.motion(context);
    final open = expanded == item.name;
    return Column(
      key: ValueKey(item.name),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (index == 0 || item.manual)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 16, 6, 9),
            child: Text(
              item.manual ? 'Añadidos a mano' : 'Mis cuadrantes',
              style: TextStyle(
                color: ink.withValues(alpha: .7),
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: CalendarSurfaces.panel(dark),
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Semantics(
                  expanded: open,
                  child: InkWell(
                    onTap: () =>
                        setState(() => expanded = open ? null : item.name),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 8, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.name,
                                  style: CalendarSurfaces.title(ink, 17),
                                ),
                              ),
                              AnimatedRotation(
                                turns: open ? .5 : 0,
                                duration: motion,
                                child: Icon(
                                  Icons.expand_more_rounded,
                                  color: ink.withValues(alpha: .55),
                                ),
                              ),
                              PopupMenuButton<_Action>(
                                tooltip: 'Opciones de ${item.name}',
                                enabled: !busy,
                                icon: Icon(
                                  Icons.more_horiz_rounded,
                                  color: ink,
                                ),
                                onSelected: (value) => run(value, item),
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: _Action.edit,
                                    child: Text('Editar cuadrante'),
                                  ),
                                  PopupMenuItem(
                                    value: _Action.remove,
                                    child: Text(
                                      'Eliminar cuadrante…',
                                      style: TextStyle(
                                        color: theme.colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Text(
                            '${item.dates} · ${item.total} ${item.total == 1 ? "turno" : "turnos"}',
                            style: TextStyle(
                              fontSize: 13,
                              color: ink.withValues(alpha: .7),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              for (final kind in item.sample) _Badge(kind),
                              if (item.total > item.sample.length)
                                Text(
                                  '+${item.total - item.sample.length}',
                                  style: TextStyle(
                                    color: ink.withValues(alpha: .65),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (motion == Duration.zero) ...[
                  if (open) _details(item, ink, accent),
                ] else
                  AnimatedSize(
                    duration: motion,
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: !open
                        ? const SizedBox(width: double.infinity)
                        : _details(item, ink, accent),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface,
        accent = CalendarSurfaces.accent(dark);
    final state = ref.watch(rosterSummariesProvider);
    return PopScope(
      canPop: kIsWeb || defaultTargetPlatform != TargetPlatform.android,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) home();
      },
      child: Scaffold(
        backgroundColor: CalendarSurfaces.background(dark),
        appBar: AppBar(
          centerTitle: true,
          backgroundColor: CalendarSurfaces.background(dark),
          leading: IconButton(
            tooltip: 'Volver al calendario',
            onPressed: busy ? null : home,
            icon: Icon(Icons.arrow_back_rounded, color: ink),
          ),
          title: Text('Cuadrantes', style: CalendarSurfaces.title(ink)),
          actions: [
            PopupMenuButton<_Action>(
              tooltip: 'Opciones de cuadrantes',
              enabled: !busy,
              icon: Icon(Icons.more_horiz_rounded, color: ink, size: 28),
              onSelected: run,
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: _Action.create,
                  child: Text('Crear cuadrante'),
                ),
                const PopupMenuItem(
                  value: _Action.scan,
                  child: Text('Reconocer cuadrante'),
                ),
                if (state.value?.isNotEmpty == true)
                  PopupMenuItem(
                    value: _Action.removeAll,
                    child: Text(
                      'Eliminar todos…',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Column(
                children: [
                  if (busy) const LinearProgressIndicator(minHeight: 2),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        try {
                          ref.invalidate(rosterSummariesProvider);
                          await ref.read(rosterSummariesProvider.future);
                        } catch (_) {
                          /* El estado muestra el botón de reintento. */
                        }
                      },
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          _actions(ink, accent, dark),
                          state.when(
                            loading: () => const SliverToBoxAdapter(
                              child: Center(
                                child: Padding(
                                  padding: EdgeInsets.all(32),
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                            ),
                            error: (_, _) => SliverToBoxAdapter(
                              child: Column(
                                children: [
                                  const Text(
                                    'No se pudieron cargar los cuadrantes.',
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        ref.invalidate(rosterSummariesProvider),
                                    child: const Text('Reintentar'),
                                  ),
                                ],
                              ),
                            ),
                            data: (items) {
                              if (items.isEmpty) {
                                return SliverToBoxAdapter(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 28,
                                      vertical: 52,
                                    ),
                                    child: Column(
                                      children: [
                                        Icon(
                                          Icons.calendar_month_outlined,
                                          color: accent,
                                          size: 40,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          'Aún no tienes cuadrantes',
                                          style: CalendarSurfaces.title(
                                            ink,
                                            17,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Crea tu primera rotación o importa un horario para ver aquí tus turnos.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: ink.withValues(alpha: .7),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }
                              return SliverPadding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  22,
                                ),
                                sliver: SliverList.builder(
                                  itemCount: items.length,
                                  itemBuilder: (_, index) =>
                                      _card(items[index], index),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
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

class _Badge extends StatelessWidget {
  const _Badge(this.kind);
  final _Kind kind;
  @override
  Widget build(BuildContext context) {
    final ink = kind.color.computeLuminance() > .18
        ? Colors.black
        : Colors.white;
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: kind.color,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .10),
        ),
      ),
      child: FittedBox(
        child: Text(
          kind.code,
          style: TextStyle(
            color: ink,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}
