import 'package:calendario2/app/components/editor_guard.dart';
import 'package:calendario2/app/components/calendar_page.dart';

import 'space_surfaces.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/model/shared_shift_type.dart';
import '../../../data/model/turno_type.dart';
import '../../roster/engine.dart';
import '../../notas/providers/notas_list_provider.dart' show noteBinOwner;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/spaces.dart';
import '../../home/providers/calendar_window.dart';
import '../../home/utils/civil_day.dart';
import '../../../data/local/calendar_database.dart';
import '../../../data/local/task_database.dart';

part 'space_panel.dart';

const colors = [
  '#9672EF',
  '#298CD8',
  '#299966',
  '#DE7835',
  '#CF5180',
  '#008B91',
];
Future<T?> dialog<T>(
  BuildContext context,
  String title,
  Widget body,
  T value, {
  String action = 'Guardar',
}) => showDialog<T>(
  context: context,
  builder: (ctx) => CalendarPage(
    child: AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, value),
          child: Text(action),
        ),
      ],
    ),
  ),
);
void message(BuildContext context, String text) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

String reason(Object e) {
  if (e is PostgrestException) {
    if (e.code == '40001') {
      return 'El evento ha cambiado. Actualiza la agenda antes de editar.';
    }
    if (e.code == '23505') return 'Ya existe un vínculo con esa cuenta.';
    if (e.message.contains('expired_invitation') || e.code == '22P02') {
      return 'Código incorrecto, caducado o ya utilizado.';
    }
    if (e.code == '42501' || e.message.contains('required')) {
      return 'No tienes permiso para esta operación.';
    }
  }
  return 'No se pudo confirmar el cambio. Comprueba la conexión y actualiza.';
}

class SpacesView extends ConsumerStatefulWidget {
  final Widget legacy;
  const SpacesView(this.legacy, {super.key});
  @override
  ConsumerState<SpacesView> createState() => _SpacesViewState();
}

class _SpacesViewState extends ConsumerState<SpacesView> {
  bool busy = false, legacy = false;
  String? preview;
  bool people = false;
  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (e) {
      if (mounted) message(context, reason(e));
    } finally {
      if (mounted) {
        ref.invalidate(spacesProvider);
        setState(() => busy = false);
      }
    }
  }

  Future<void> action(String op, RowData args) => run(() async {
    final result = await Spaces.call(op, args);
    if (!mounted) return;
    if (result['code'] != null) {
      final code = result['code'] as String;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Invitación personal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Entrega este código solo a la persona indicada. La primera cuenta que lo acepte quedará vinculada. Caduca en 48 horas.',
              ),
              const SizedBox(height: 14),
              SelectableText(code),
              const SizedBox(height: 8),
              const Text(
                'Después comprueba la vinculación y elige qué calendarios compartir.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copiar código'),
            ),
          ],
        ),
      );
    } else if (op == 'accept') {
      message(
        context,
        'Vínculo aceptado. Verás los calendarios que te asignen.',
      );
    }
  });
  Future<void> add(String op) async {
    String name = '', color = colors.first;
    final ok = await dialog(
      context,
      {
        'person': 'Invitar a una persona',
        'accept': 'Aceptar invitación',
        'create': 'Nuevo calendario',
        'group': 'Nuevo grupo',
      }[op]!,
      StatefulBuilder(
        builder: (ctx, update) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: true,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: op == 'accept'
                    ? 'Código de invitación'
                    : op == 'person'
                    ? 'Nombre para reconocerla'
                    : 'Nombre',
              ),
              onChanged: (v) => name = v.trim(),
            ),
            if (op == 'create') ...[
              const Text(
                'Solo tú tendrás acceso al crearlo. Para añadir un evento, selecciona el día en la agenda y pulsa Añadir turno o Añadir nota. Elige el calendario en «Guardar en».',
              ),
              Wrap(
                children: [
                  for (final col in colors)
                    IconButton(
                      tooltip: col,
                      onPressed: () => update(() => color = col),
                      icon: Icon(
                        col == color ? Icons.check_circle : Icons.circle,
                        color: tint({'color': col}),
                      ),
                    ),
                ],
              ),
            ],
            if (op == 'person')
              const Text(
                'Se generará un código de un solo uso. Vincular una persona no le da acceso por sí solo.',
              ),
          ],
        ),
      ),
      true,
      action: op == 'accept' ? 'Aceptar' : 'Crear',
    );
    if (ok != true || !mounted) return;
    if (name.isEmpty) {
      message(context, 'Completa el campo.');
      return;
    }
    await action(
      op,
      op == 'accept' ? {'code': name} : {'name': name, 'color': color},
    );
  }

  Future<void> remove(RowData a) async {
    if (await dialog(
              context,
              'Retirar ${a['name']}',
              const Text(
                'Se quitarán los permisos asociados a este vínculo. Se conservan los eventos y los demás permisos.',
              ),
              true,
              action: 'Retirar',
            ) ==
            true &&
        mounted) {
      await action('remove', {'audience': a['id']});
    }
  }

  Widget audience(Spaces s, RowData a) {
    final group = a['kind'] == 'group';
    return CalendarCard(
      child: ExpansionTile(
        key: PageStorageKey(a['id']),
        leading: CalendarMark(
          group ? Icons.groups_outlined : Icons.person_outline,
        ),
        title: Text(a['name']),
        subtitle: Text(
          group
              ? '${(a['people'] as List? ?? []).length} personas'
              : a['account'] == null
              ? 'Invitación pendiente'
              : 'Cuenta vinculada · ${a['account'].substring(0, 8)}',
        ),
        children: [
          if (!group && a['account'] == null)
            TextButton(
              onPressed: () => action('invite', {'audience': a['id']}),
              child: const Text('Sustituir código de invitación'),
            ),
          if (group) ...[
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Cada integrante recibe los permisos del grupo en todos sus calendarios.',
              ),
            ),
            for (final p in s.audiences.where((e) => e['kind'] == 'person'))
              CheckboxListTile(
                value: (a['people'] as List? ?? []).contains(p['id']),
                title: Text(p['name']),
                subtitle: p['account'] == null
                    ? const Text('Pendiente de aceptar')
                    : null,
                onChanged: p['account'] == null
                    ? null
                    : (v) => action('membership', {
                        'audience': a['id'],
                        'person': p['id'],
                        'enabled': v,
                      }),
              ),
          ],
          TextButton(
            onPressed: () => remove(a),
            child: Text(group ? 'Eliminar grupo' : 'Desvincular persona'),
          ),
        ],
      ),
    );
  }

  Widget calendar(Spaces s, RowData c, RowData? as) {
    final owner = c['level'] == 3;
    final rights = c['rights'] as Map? ?? {};
    final access = as == null ? c['level'] : effective(c, as, s.audiences);
    final names = s.audiences
        .where((a) => rights.containsKey(a['id']))
        .map((a) => a['name'])
        .join(', ');
    if (as != null) {
      return CalendarCard(
        child: ListTile(
          leading: CalendarMark(Icons.calendar_month_outlined, color: tint(c)),
          title: Text(c['name']),
          subtitle: Text(levels[access]),
        ),
      );
    }
    final count = (c['members'] as List? ?? []).length;
    return CalendarCard(
      child: ExpansionTile(
        key: PageStorageKey(c['id']),
        leading: CalendarMark(
          s.hidden.contains(c['id'])
              ? Icons.visibility_off_outlined
              : owner
              ? Icons.calendar_month_outlined
              : Icons.people_outline,
          color: tint(c),
        ),
        title: Text(c['name']),
        subtitle: Text(
          [
            if (s.calendars
                    .where((other) => other['name'] == c['name'])
                    .length >
                1)
              c['id'].substring(0, 6),
            if (c['legacy'] == true) 'Sincronización anterior',
            if (s.hidden.contains(c['id'])) 'Oculto en mi agenda',
            if (!owner)
              levels[access]
            else if (names.isEmpty && count == 0)
              'Solo yo'
            else ...[
              if (names.isNotEmpty) 'Compartido con $names',
              if (count > 0) '$count miembros anteriores',
            ],
          ].join(' · '),
        ),
        children: [
          CalendarSurfaces.divider(Theme.of(context).colorScheme.onSurface),
          ListTile(
            leading: const Icon(Icons.verified_user_outlined),
            title: Text('Tu acceso · ${levels[access]}'),
            subtitle: Text(
              owner
                  ? 'Los permisos de los grupos se suman. Ocultar el calendario no retira el acceso.'
                  : 'Los permisos dependen del propietario y de los grupos a los que perteneces.',
            ),
          ),
          SwitchListTile(
            title: const Text('Mostrar en mi agenda'),
            subtitle: const Text('Solo cambia este dispositivo'),
            value: !s.hidden.contains(c['id']),
            onChanged: (v) => run(() => s.visible(c['id'], v)),
          ),
          if (c['legacy'] != true)
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Ajustes, historial y papelera'),
              onTap: () => run(() => openPanel(context, s, c)),
            ),
          if (spaceAllows(c, 1) && c['legacy'] != true)
            ListTile(
              leading: const Icon(Icons.library_add_outlined),
              title: const Text('Copiar un cuadrante o notas'),
              onTap: () => run(() => copyLocal(context, c)),
            ),
          if (owner) ...[
            const Divider(),
            const ListTile(
              title: Text('Gestionar acceso'),
              subtitle: Text(
                'Se aplica el permiso más amplio. Sin asignar solo retira el permiso directo. Revisa también los grupos y los miembros anteriores.',
              ),
            ),
            if (s.audiences.isEmpty)
              TextButton(
                onPressed: () => add('person'),
                child: const Text('Invitar a una persona'),
              ),
            for (final a in s.audiences)
              ListTile(
                title: Text(a['name']),
                isThreeLine: true,
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a['kind'] == 'group'
                          ? 'Grupo'
                          : a['account'] == null
                          ? 'Pendiente'
                          : 'Efectivo · ${levels[effective(c, a, s.audiences)]}',
                    ),
                    if (a['kind'] == 'person' &&
                        a['account'] != null &&
                        effective(c, a, s.audiences) > 0)
                      Text(accessSources(c, a, s.audiences)),
                    if (rights[a['id']] == 2)
                      TextButton(
                        onPressed: () => run(() => limitsDialog(context, c, a)),
                        child: const Text('Permisos por operación'),
                      ),
                    DropdownButton<int>(
                      isExpanded: true,
                      value: rights[a['id']] ?? 0,
                      items: [
                        for (int i = 0; i < 3; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(i == 0 ? 'Sin asignar' : levels[i]),
                          ),
                      ],
                      onChanged: a['kind'] == 'person' && a['account'] == null
                          ? null
                          : (v) => action('access', {
                              'calendar': c['id'],
                              'audience': a['id'],
                              'level': v,
                            }),
                    ),
                  ],
                ),
              ),
            for (final id in c['members'] ?? [])
              ListTile(
                title: Text('Miembro anterior · ${id.substring(0, 8)}'),
                trailing: TextButton(
                  onPressed: () async {
                    if (await dialog(
                              context,
                              'Retirar permiso anterior',
                              const Text(
                                'También se invalidará el código anterior de este calendario. Se conservan los demás permisos.',
                              ),
                              true,
                              action: 'Retirar',
                            ) ==
                            true &&
                        mounted) {
                      await action('remove_legacy', {
                        'calendar': c['id'],
                        'person': id,
                      });
                    }
                  },
                  child: const Text('Retirar'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (legacy) {
      return Column(
        children: [
          TextButton.icon(
            onPressed: () => setState(() => legacy = false),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Mis calendarios'),
          ),
          Expanded(child: widget.legacy),
        ],
      );
    }
    final state = ref.watch(spacesProvider);
    final s = ref.watch(activeSpacesProvider);
    final previous = ListTile(
      leading: const Icon(Icons.sync),
      title: const Text('Sincronización anterior'),
      subtitle: const Text('Cuadrante local y códigos de 12 caracteres'),
      onTap: () => setState(() => legacy = true),
    );
    if (s == null) {
      return state.isLoading
          ? const CalendarLoading('Cargando calendarios…')
          : ListView(
              children: [
                ListTile(
                  title: const Text('No se pudieron cargar los calendarios'),
                  trailing: IconButton(
                    tooltip: 'Reintentar',
                    onPressed: () => ref.invalidate(spacesProvider),
                    icon: const Icon(Icons.refresh),
                  ),
                ),
                previous,
              ],
            );
    }
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final dark = theme.brightness == Brightness.dark;
    final motion = CalendarSurfaces.motion(context);
    final accent = CalendarSurfaces.accent(dark);
    final style = CalendarSurfaces.title(ink.withValues(alpha: .74), 15);
    Widget actions(bool contacts) {
      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: dark
                    ? CalendarSurfaces.darkBackground
                    : Colors.white,
                shape: shape,
                minimumSize: const Size(0, 46),
              ),
              onPressed: () => add(contacts ? 'person' : 'create'),
              icon: Icon(contacts ? Icons.person_add_outlined : Icons.add),
              label: Text(contacts ? 'Invitar persona' : 'Nuevo calendario'),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: accent,
                shape: shape,
                minimumSize: const Size(0, 44),
              ),
              onPressed: () => add(contacts ? 'group' : 'accept'),
              icon: Icon(
                contacts ? Icons.group_add_outlined : Icons.key_outlined,
              ),
              label: Text(contacts ? 'Nuevo grupo' : 'Aceptar código personal'),
            ),
          ],
        ),
      );
    }

    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(5, 16, 5, 6),
      child: Text(label, style: style),
    );
    final as = s.audiences.where((e) => e['id'] == preview).firstOrNull;
    final visible = s.calendars.where(
      (c) => as == null || effective(c, as, s.audiences) > 0,
    );
    return AbsorbPointer(
      absorbing: busy,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(spacesProvider);
          try {
            await ref.read(spacesProvider.future);
          } catch (_) {
            /* Error shown by the panel */
          }
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SpaceTabs(
                            people: people,
                            select: (value) {
                              if (value != people) {
                                setState(() {
                                  people = value;
                                  preview = null;
                                });
                              }
                            },
                          ),
                        ),
                        IconButton(
                          tooltip: 'Actualizar',
                          onPressed: () => ref.invalidate(spacesProvider),
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                  ),
                  if (busy || state.isLoading) const LinearProgressIndicator(),
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey((people, as?['id'])),
                      duration: motion,
                      tween: Tween(
                        begin: motion == Duration.zero ? 1.0 : 0.0,
                        end: 1.0,
                      ),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, child) => Transform.translate(
                        offset: Offset((people ? 14 : -14) * (1 - v), 0),
                        child: Opacity(opacity: v, child: child),
                      ),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          if (!people && as == null)
                            CalendarCard(
                              child: ListTile(
                                trailing: const Icon(Icons.chevron_right),
                                leading: CalendarMark(
                                  s.offline
                                      ? Icons.cloud_off
                                      : s.cacheError
                                      ? Icons.warning_amber
                                      : Icons.sync,
                                ),
                                title: Text(
                                  s.offline
                                      ? 'Sin conexión · copia local'
                                      : s.cacheError
                                      ? 'Revisar sincronización'
                                      : 'Sincronización y diagnóstico',
                                ),
                                subtitle: Text(
                                  'Pendientes en este dispositivo · ${Spaces.visibilityStore == null ? 0 : SpaceStore(s.uid, Spaces.visibilityStore!).pending.length}',
                                ),
                                onTap: () =>
                                    run(() => openPanel(context, s, null)),
                              ),
                            ),
                          if (people) ...[
                            actions(true),
                            const CalendarCard(
                              child: ListTile(
                                leading: CalendarMark(Icons.info_outline),
                                title: Text('Cómo compartir'),
                                subtitle: Text(
                                  'Invita a una persona. Cuando acepte, abre el calendario y elige su permiso en Gestionar acceso.',
                                ),
                              ),
                            ),
                            for (final kind in ['person', 'group']) ...[
                              heading(kind == 'person' ? 'Personas' : 'Grupos'),
                              if (!s.audiences.any((a) => a['kind'] == kind))
                                Text(
                                  kind == 'person'
                                      ? 'Aún no has invitado a nadie.'
                                      : 'Agrupa personas para darles el mismo acceso.',
                                ),
                              for (final a in s.audiences.where(
                                (a) => a['kind'] == kind,
                              ))
                                audience(s, a),
                            ],
                          ] else ...[
                            if (s.audiences.isNotEmpty)
                              CalendarCard(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.visibility_outlined,
                                        color: accent,
                                        size: 21,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            isExpanded: true,
                                            icon: Icon(
                                              Icons.unfold_more,
                                              color: accent,
                                            ),
                                            value: as?['id'] ?? '',
                                            items: [
                                              const DropdownMenuItem(
                                                value: '',
                                                child: Text('Ver como yo'),
                                              ),
                                              for (final a in s.audiences)
                                                DropdownMenuItem(
                                                  value: a['id'],
                                                  child: Text(
                                                    'Ver como ${a['name']} · ${a['kind'] == 'group' ? 'grupo' : 'persona'}',
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                            ],
                                            onChanged: (v) =>
                                                setState(() => preview = v),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (as != null) ...[
                              const Text(
                                'Vista previa de los permisos que has concedido. Solo aparecen los calendarios que compartes.',
                              ),
                              TextButton(
                                onPressed: () => setState(() => preview = null),
                                child: const Text('Salir de la vista previa'),
                              ),
                              if (visible.isEmpty)
                                const Text('Sin calendarios asignados.'),
                              for (final c in visible) calendar(s, c, as),
                            ] else ...[
                              actions(false),
                              heading('Creados por mí'),
                              if (!visible.any((c) => c['level'] == 3))
                                const Text(
                                  'Crea tu primer calendario. Solo tú podrás verlo hasta que des acceso.',
                                ),

                              for (final c in visible.where(
                                (c) => c['level'] == 3,
                              ))
                                calendar(s, c, null),
                              if (visible.any((c) => c['level'] != 3))
                                heading('Compartidos conmigo'),
                              for (final c in visible.where(
                                (c) => c['level'] != 3,
                              ))
                                calendar(s, c, null),
                              heading('Otras opciones'),
                              CalendarCard(child: previous),
                            ],
                          ],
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

Future<void> copyLocal(BuildContext context, RowData c) async {
  final shifts = await CalendarioDB.db.getCuadranteList();
  final notes = await NotasDB.instance.getNotesFromDB();
  if (!context.mounted) return;
  final names = shifts.map((e) => e.cuadranteName).whereType<String>().toSet();
  String? name;
  final selected = <int>{};
  final ok = await dialog(
    context,
    'Copiar a ${c['name']}',
    StatefulBuilder(
      builder: (ctx, update) => SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Se crea una copia independiente, visible para quienes tengan acceso. Las notas incluyen ubicación y texto. Las series se copian solo en su fecha inicial.',
            ),
            DropdownButton<String>(
              isExpanded: true,
              value: name,
              hint: const Text('Sin cuadrante'),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Sin cuadrante'),
                ),
                for (final n in names)
                  DropdownMenuItem(value: n, child: Text(n)),
              ],
              onChanged: (v) => update(() => name = v),
            ),
            Text(
              '${shifts.where((e) => name != null && e.cuadranteName == name).length} turnos · ${selected.length} notas',
            ),
            for (final n in notes)
              if (n.id != null && n.startTimeMilliseconds != null)
                CheckboxListTile(
                  value: selected.contains(n.id),
                  title: Text(n.title ?? 'Nota'),
                  subtitle: Text(
                    civil(
                      DateTime.fromMillisecondsSinceEpoch(
                        n.startTimeMilliseconds!,
                      ),
                    ),
                  ),
                  onChanged: (v) => update(() {
                    if (v == true) {
                      selected.add(n.id!);
                    } else {
                      selected.remove(n.id);
                    }
                  }),
                ),
          ],
        ),
      ),
    ),
    true,
    action: 'Copiar',
  );
  if (ok != true) return;
  final items = [
    for (final t in shifts)
      if (name != null && t.cuadranteName == name && t.dateTime != null)
        {
          'kind': 'shift',
          'key': t.syncKey ?? 'local-${t.id}-${civil(t.dateTime!)}',
          'day': civil(t.dateTime!),
          'title': t.title,
          'description': t.description,
          'start': t.startHour,
          'end': t.endHour,
          'color': t.color,
        },
    for (final n in notes)
      if (selected.contains(n.id))
        {
          'kind': 'note',
          'key': n.syncKey ?? 'local-${n.id}-${n.startTimeMilliseconds}',
          'day': civil(
            DateTime.fromMillisecondsSinceEpoch(n.startTimeMilliseconds!),
          ),
          'title': n.title,
          'content': n.notes,
          'site': n.site,
          'start': n.startTimeMilliseconds,
          'end': n.endTimeMilliseconds,
        },
  ];
  final count = await Spaces.client.rpc(
    'calendar_copy',
    params: {'destination': c['id'], 'items': items},
  );
  if (context.mounted) {
    message(
      context,
      '$count registros añadidos. Se omitieron las copias existentes.',
    );
  }
}

class SpaceDay extends ConsumerWidget {
  final DateTime day;
  const SpaceDay(this.day, {super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spaces = ref.watch(activeSpacesProvider);
    if (ref.watch(spacesProvider).hasError) {
      return TextButton(
        onPressed: () => ref.invalidate(spacesProvider),
        child: const Text('Calendarios sin conexión · Reintentar'),
      );
    }
    if (spaces == null) return const SizedBox.shrink();
    final events =
        ref.watch(sharedDaysProvider)[civilDay(day)] ?? const <CloudEvent>[];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (spaces.offline) const Text('Sin conexión · copia local'),
        if (ref.watch(cloudMonthProvider).hasError)
          TextButton(
            onPressed: () => ref.invalidate(cloudMonthProvider),
            child: const Text('Sin conexión · Reintentar'),
          ),
        for (final e in events)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              e.note ? Icons.sticky_note_2_outlined : Icons.work_outline,
              color: e.displayColor,
            ),
            title: Text(e.title),
            subtitle: Text('${e.calendar['name']} · ${e.time}'),
            onTap: () => openEvent(context, ref, day, e),
          ),
      ],
    );
  }
}

Future<void> openEvent(
  BuildContext context,
  WidgetRef ref,
  DateTime day,
  CloudEvent event,
) async {
  final saved = await Navigator.push<bool>(
    context,
    MaterialPageRoute(builder: (_) => EventForm(day, event)),
  );
  if (saved == true && context.mounted) ref.invalidate(cloudMonthProvider);
}

class EventForm extends StatefulWidget {
  final DateTime day;
  final CloudEvent event;
  const EventForm(this.day, this.event, {super.key});
  @override
  State<EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<EventForm> {
  late final e = widget.event;
  late final c = e.calendar;
  late final note = e.note;
  late DateTime day = widget.day;
  late String title = e.title,
      detail = e.row[note ? 'content' : 'description'] ?? '',
      site = e.row['site'] ?? '';
  late String start = e.time.isNotEmpty ? e.time : '08:00',
      end = note
          ? e.row['end_time_ms'] == null
                ? start
                : DateTime.fromMillisecondsSinceEpoch(e.row['end_time_ms'])
                      .toIso8601String()
                      .substring(11, 16)
          : (e.row['end_hour']?.toString().isNotEmpty ?? false)
          ? e.row['end_hour']
          : '16:00';
  Record get snapshot => (day, title, detail, site, start, end);
  late final Record initial = snapshot;
  bool saving = false;
  bool get edit => spaceAllows(c, 2);
  Future<void> clock(bool first) async {
    final p = (first ? start : end).split(':');
    final v = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(p.first) ?? 8,
        minute: int.tryParse(p.last) ?? 0,
      ),
    );
    if (v == null || !mounted) return;
    final h =
        '${v.hour.toString().padLeft(2, '0')}:${v.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (first) {
        start = h;
      } else {
        end = h;
      }
    });
  }

  Future<void> save({bool remove = false}) async {
    if (!(remove ? spaceAllows(c, 4) : edit) || saving) return;
    if (remove &&
        await dialog(
              context,
              'Eliminar evento',
              Text('Se eliminará de ${c['name']} para todas las personas.'),
              true,
              action: 'Eliminar',
            ) !=
            true) {
      return;
    }
    if (!mounted) return;
    if (!remove && title.trim().isEmpty) {
      message(context, 'Escribe un título.');
      return;
    }
    setState(() => saving = true);
    try {
      if (remove) {
        await e.remove();
      } else {
        final date = civil(day);
        final from = DateTime.parse('${date}T$start');
        var to = DateTime.parse('${date}T$end');
        if (to.isBefore(from)) {
          to = DateTime(to.year, to.month, to.day + 1, to.hour, to.minute);
        }
        if (note && date == e.day) {
          final originalEnd = e.row['end_time_ms'];
          if (originalEnd != null) {
            final d = DateTime.fromMillisecondsSinceEpoch(originalEnd);
            if (civil(d).compareTo(date) > 0) {
              to = DateTime(d.year, d.month, d.day, to.hour, to.minute);
            }
          }
        }
        await writeShared('save_shared_calendar_${note ? 'note' : 'shift'}', {
          'p_calendar_id': c['id'],
          'p_sync_key': e.row['sync_key'],
          'p_expected_revision': e.row['revision'] ?? 0,
          'p_title': title.trim(),
          if (note) ...{
            'p_note_date': date,
            'p_content': detail,
            'p_site': site,
            'p_start_time_ms': from.millisecondsSinceEpoch,
            'p_end_time_ms': to.millisecondsSinceEpoch,
            'p_is_important': e.row['is_important'] ?? false,
            'p_notification_mode': e.row['notification_mode'] ?? 'notificacion',
          } else ...{
            'p_shift_date': date,
            'p_start_hour': start,
            'p_end_hour': end,
            'p_description': detail,
            'p_color': e.row['color'] ?? c['color'],
          },
        }, uid: c['_uid'] ?? Spaces.client.auth.currentUser!.id);
      }
      if (mounted) Navigator.pop(context, true);
    } on QueuedChange {
      if (mounted) {
        message(context, 'Pendiente de enviar · Mis calendarios');
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => saving = false);
        message(context, reason(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) => EditorGuard(
    dirty: edit && snapshot != initial,
    busy: saving,
    child: CalendarPage(
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Cerrar',
            icon: const Icon(Icons.close),
            onPressed: saving ? null : () => Navigator.maybePop(context),
          ),
          actions: [
            if (edit)
              IconButton(
                tooltip: 'Guardar',
                icon: const Icon(Icons.check_circle_rounded),
                onPressed: saving ? null : () => save(),
              ),
          ],
          title: Text(
            edit
                ? 'Editar evento'
                : spaceAllows(c, 4)
                ? 'Evento'
                : 'Solo lectura',
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              CalendarCard(
                child: ListTile(
                  leading: CalendarMark(
                    Icons.calendar_month_outlined,
                    color: e.displayColor,
                  ),
                  title: Text(c['name']),
                  subtitle: Text(
                    note
                        ? 'Nota'
                        : e.binding == null
                        ? 'Turno'
                        : 'Turno · Puedes personalizar el color en «Tipos de turno» en este dispositivo.',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                readOnly: !edit,
                initialValue: title,
                decoration: const InputDecoration(labelText: 'Título'),
                onChanged: (v) => setState(() => title = v),
              ),
              ListTile(
                title: Text(civil(day)),
                leading: const CalendarMark(Icons.date_range),
                onTap: !edit
                    ? null
                    : () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: day,
                          firstDate: DateTime(1900),
                          lastDate: DateTime(2200),
                        );
                        if (d != null && mounted) setState(() => day = d);
                      },
              ),
              Wrap(
                children: [
                  TextButton(
                    onPressed: edit ? () => clock(true) : null,
                    child: Text('Inicio $start'),
                  ),
                  TextButton(
                    onPressed: edit ? () => clock(false) : null,
                    child: Text(
                      'Fin $end${end.compareTo(start) < 0 ? " (+1 día)" : ""}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                readOnly: !edit,
                initialValue: detail,
                minLines: 3,
                maxLines: null,
                decoration: const InputDecoration(labelText: 'Descripción'),
                onChanged: (v) => setState(() => detail = v),
              ),
              if (note)
                TextFormField(
                  readOnly: !edit,
                  initialValue: site,
                  decoration: const InputDecoration(labelText: 'Ubicación'),
                  onChanged: (v) => setState(() => site = v),
                ),
              const SizedBox(height: 18),
              if (edit) ...[
                Text('Visible para quienes tienen acceso a ${c['name']}.'),
              ],
              if (spaceAllows(c, 4)) ...[
                TextButton(
                  onPressed: saving ? null : () => save(remove: true),
                  child: const Text('Eliminar'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
