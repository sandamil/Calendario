part of 'spaces_view.dart';

Future<void> limitsDialog(
  BuildContext context,
  RowData c,
  RowData audience,
) async {
  final limits = await spaceTool(c['id'], 'limits') as Map;
  int mask = limits[audience['id']] ?? 7;
  if (!context.mounted) return;
  final ok = await dialog(
    context,
    'Permisos de ${audience['name']}',
    StatefulBuilder(
      builder: (_, update) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'La lectura se mantiene. Si tiene acceso por otros grupos se suman los permisos.',
          ),
          for (final entry in {
            1: 'Añadir',
            2: 'Editar y restaurar',
            4: 'Eliminar',
          }.entries)
            CheckboxListTile(
              value: (entry.key & mask) != 0,
              title: Text(entry.value),
              onChanged: (_) => update(() => mask ^= entry.key),
            ),
        ],
      ),
    ),
    true,
  );
  if (ok == true) {
    await spaceTool(c['id'], 'access', {
      'audience': audience['id'],
      'mask': mask,
    });
  }
}

Future<void> openPanel(
  BuildContext context,
  Spaces spaces,
  RowData? calendar,
) async {
  final store = SpaceStore(spaces.uid, await SharedPreferences.getInstance());
  if (!context.mounted || !store.active) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => SpacePanel(spaces, store, calendar)),
  );
}

class SpacePanel extends StatefulWidget {
  const SpacePanel(this.spaces, this.store, this.calendar, {super.key});
  final Spaces spaces;
  final SpaceStore store;
  final RowData? calendar;
  @override
  State<SpacePanel> createState() => _Panel();
}

class _Panel extends State<SpacePanel> {
  SpaceStore get store => widget.store;
  RowData get c => widget.calendar!;
  String get id => c['id'];
  bool busy = false;
  String? status;
  Future<void> run(Future<void> Function() task) async {
    if (busy || !store.active) return;
    setState(() {
      busy = true;
      status = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) status = e is FormatException ? e.message : reason(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(
    String title,
    String detail, {
    String action = 'Confirmar',
  }) async {
    if (!mounted || !store.active) return false;
    return await dialog(context, title, Text(detail), true, action: action) ==
            true &&
        store.active;
  }

  Future<int?> choose(String title, List<String> items) async {
    if (!mounted || !store.active) return null;
    if (items.isEmpty) {
      status = 'No hay elementos disponibles.';
      return null;
    }
    return showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: items.length + 1,
          itemBuilder: (_, i) => i == 0
              ? ListTile(
                  title: Text(
                    title,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                )
              : ListTile(
                  title: Text(items[i - 1]),
                  onTap: () => Navigator.pop(ctx, i - 1),
                ),
        ),
      ),
    );
  }

  Future<void> style() async {
    final key = '${store.prefix}style.$id';
    final name = TextEditingController(text: c['name']);
    String color = c['color'];
    final ok = await dialog(
      context,
      'Solo en este dispositivo',
      StatefulBuilder(
        builder: (_, update) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Nombre visible'),
            ),
            Wrap(
              children: [
                for (final col in colors)
                  IconButton(
                    icon: Icon(
                      color == col ? Icons.check_circle : Icons.circle,
                      color: tint({'color': col}),
                    ),
                    onPressed: () => update(() => color = col),
                  ),
              ],
            ),
            TextButton(
              onPressed: () => update(() {
                name.text = c['_originalName'];
                color = c['_originalColor'];
              }),
              child: const Text('Recuperar estilo original'),
            ),
            const Text('Los colores de cada turno se mantienen.'),
          ],
        ),
      ),
      true,
    );
    if (ok == true && store.active) {
      final prefs = <String, dynamic>{
        if (name.text.trim().isNotEmpty &&
            name.text.trim() != c['_originalName'])
          'name': name.text.trim(),
        if (color != c['_originalColor']) 'color': color,
      };
      await store.put(key, prefs);
      status = 'Estilo guardado. Vuelve a Mis calendarios para verlo.';
    }
  }

  Future<void> history() async {
    int? before;
    while (mounted && store.active) {
      final events = rows(await spaceTool(id, 'history', {'before': ?before}));
      final selection = await choose('Actividad desde la actualización', [
        for (final r in events)
          '${r['action']} · ${r['kind']} · ${r['event_day'] ?? ""}\n${r['actor']} · ${DateTime.parse(r['at_time']).toLocal().toString().split(".").first} · v${r['revision']}',
        if (events.length == 100) 'Más antiguos',
      ]);
      if (selection == null || selection < events.length) return;
      before = events.last['seq'];
    }
  }

  Future<void> trash() async {
    final events = <CloudEvent>[];
    for (final note in [false, true]) {
      String? last;
      while (store.active) {
        var q = Spaces.client
            .from(note ? 'shared_calendar_notes' : 'shared_calendar_shifts')
            .select()
            .eq('calendar_id', id)
            .eq('is_deleted', true);
        if (last != null) q = q.gt('sync_key', last);
        final page = await q.order('sync_key').limit(200);
        if (page.isEmpty) break;
        events.addAll(page.map((r) => CloudEvent(c, r, note)));
        last = page.last['sync_key'];
      }
    }
    final index = await choose('Papelera · restaurar para todos', [
      for (final e in events) '${e.day} · ${e.title}',
    ]);
    if (index == null) return;
    final e = events[index];
    if (!await confirm(
      '¿Restaurar el evento?',
      '${e.day} · ${e.title}\nSe volverá a mostrar a todos los participantes.',
    )) {
      return;
    }
    await sendShared(saveOperation(e.note), saveParams(e.row, e.note));
    status = 'Evento restaurado.';
  }

  Future<void> share(bool pattern) async {
    final all = await CalendarioDB.db.getCuadranteList();
    final names =
        all.map((e) => e.cuadranteName).whereType<String>().toSet().toList()
          ..sort();
    final ix = await choose('Cuadrante de origen', names);
    if (ix == null) return;
    final name = names[ix];
    final shifts =
        all.where((e) => e.cuadranteName == name && e.dateTime != null).toList()
          ..sort((a, b) => a.dateTime!.compareTo(b.dateTime!));
    if (shifts.isEmpty) return;
    if (pattern) {
      final start = civilDay(shifts.first.dateTime!);
      final end = civilDay(shifts.last.dateTime!);
      final map = <String, RowData>{};
      for (final day in shifts) {
        final k = civil(day.dateTime!);
        if (map.containsKey(k)) {
          throw const FormatException(
            'Hay varios turnos por día. Selecciona un cuadrante de una sola rotación.',
          );
        }
        map[k] = linkFields(day)..remove('shift_date');
      }
      final pattern = <RowData>[];
      for (
        var d = start;
        !d.isAfter(end) && pattern.length < 366;
        d = DateTime(d.year, d.month, d.day + 1)
      ) {
        pattern.add(map[civil(d)] ?? {'title': '?'});
      }
      final cycle = detectCycle(pattern.map(fingerprint).toList());
      final size = cycle != null && cycle.exceptions.isEmpty
          ? cycle.codes.length
          : pattern.length;
      final data = pattern.take(size).toList();
      if (!await confirm(
        'Compartir plantilla «$name»',
        'Se publicarán $size posiciones de los primeros ${pattern.length} días, con nombres, descripciones, horarios y colores. Los huecos se indican con ?. No se envían las fechas.\n\n${data.map((d) => d["title"]).join(" · ")}',
      )) {
        return;
      }
      await spaceTool(id, 'publish', {'name': name, 'pattern': data});
      status = 'Plantilla publicada.';
      return;
    }
    final key =
        '${store.linkPrefix}${fingerprint({"calendar": id, "name": name})}';
    final link = store.read(key) ?? {'calendar': id, 'name': name};
    final plan = await loadLinkPlan(store, link);
    if (!await confirm(
      'Vincular $name a ${c["name"]}',
      '${plan.writes.length} cambios. Las altas y ediciones futuras de este cuadrante se enviarán desde este dispositivo mientras el calendario esté visible y la aplicación abierta. Los borrados locales y los cambios de otras personas se conservan para revisión.\n\n${plan.differences.take(100).join("\n")}${plan.differences.length > 100 ? "\\nVista parcial, primeras 100 diferencias." : ""}',
      action: 'Vincular',
    )) {
      return;
    }
    await commitLink(store, key, link, plan);
    status = 'Vínculo activo. Se han enviado ${plan.writes.length} cambios.';
  }

  Future<void> patterns() async {
    final list = rows(await spaceTool(id, 'patterns'));
    final i = await choose('Plantillas compartidas', [
      for (final r in list) '${r["label"]} · ${r["pattern"].length} días',
    ]);
    if (i == null) return;
    final row = list[i], data = rows(row['pattern']);
    final remove = c['level'] == 3 || row['mine'] == true;
    final option = await choose(data.map((r) => r['title']).join(' · '), [
      'Guardar copia local y tipos de turno',
      if (remove) 'Retirar plantilla compartida',
    ]);
    if (option == null || !store.active) return;
    if (option == 1) {
      if (await confirm('¿Retirar plantilla?', row['label'])) {
        await spaceTool(id, 'remove_pattern', {'id': row['id']});
      }
      return;
    }
    final types = <String, TurnoType>{};
    final codes = <String>[], ids = <String, String>{};
    for (final r in data) {
      final t = receivedType(r, c['color']);
      if (t == null || t.title == '?') {
        codes.add('?');
        continue;
      }
      final key = bindingKey(store.uid, id, t);
      types[key] = t;
      final code = t.title!.toUpperCase();
      if (code.length > 36 || ids[code] != null && ids[code] != key) {
        throw const FormatException('Códigos ambiguos en la plantilla.');
      }
      ids[code] = key;
      codes.add(code);
    }
    final storage = 'roster.templates.v1.${noteBinOwner()}';
    final saved = jsonDecode(store.prefs.getString(storage) ?? '{}') as RowData;
    final key = '${row["label"]} · ${row["id"].substring(0, 8)}';
    if (saved.containsKey(key)) {
      throw const FormatException(
        'Esta plantilla ya está guardada. Se mantiene la copia local.',
      );
    }
    final result = await CalendarioDB.db.ensureSharedTypes(
      types,
      stillActive: () => store.active,
    );
    if (!store.active) return;
    saved[key] = {
      'codes': codes,
      'links': {
        for (final entry in ids.entries)
          entry.key: result.links[entry.value]!.id,
      },
    };
    await store.put(storage, saved);
    status = 'Abre Reconocer cuadrante → Usar plantilla para elegir fechas y revisar.';
  }

  Future<void> pending(String key) async {
    final item = store.read(key);
    if (item == null) return;
    final p = item['params'] as RowData;
    final op = item['op'] as String;
    final note = op.endsWith('_note');
    final cid = p['p_calendar_id'];
    final hasAccess = widget.spaces.calendars.any(
      (c) => c['id'] == cid && c['level'] >= 2,
    );
    RowData? remote;
    if (hasAccess && !widget.spaces.offline) {
      remote = await Spaces.client
          .from(note ? 'shared_calendar_notes' : 'shared_calendar_shifts')
          .select()
          .eq('calendar_id', cid)
          .eq('sync_key', p['p_sync_key'])
          .maybeSingle();
    }
    final i = await choose(
      'Local · ${p["p_title"] ?? "Eliminar"} · ${p["p_note_date"] ?? p["p_shift_date"] ?? ""} · ${p["p_content"] ?? p["p_description"] ?? ""}\nCompartido · ${remote?["title"] ?? "Sin consultar"} · ${remote?["content"] ?? remote?["description"] ?? ""}',
      [
        'Descartar solicitud local',
        if (hasAccess && !widget.spaces.offline)
          'Reintentar mi cambio con la versión mostrada',
      ],
    );
    if (i == null ||
        !await confirm(
          'Confirmar decisión',
          i == 0
              ? 'Se elimina únicamente la solicitud pendiente.'
              : 'Se enviará el cambio al calendario compartido.',
        )) {
      return;
    }
    if (i == 1) {
      await sendShared(op, {
        ...p,
        'p_expected_revision': remote?['revision'] ?? p['p_expected_revision'],
      });
    }
    await store.prefs.remove(key);
  }

  @override
  Widget build(BuildContext context) {
    Widget tile(
      String title,
      IconData icon,
      Future<void> Function() fn, [
      String? subtitle,
    ]) => ListTile(
      leading: CalendarMark(icon),
      trailing: const Icon(Icons.chevron_right, size: 19),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      onTap: busy ? null : () => run(fn),
    );
    final general = widget.calendar == null;
    final alert = general ? '' : '${store.prefix}alert.$id';
    final theme = Theme.of(context);
    final bg = CalendarSurfaces.background(theme.brightness == Brightness.dark);
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          general ? 'Sincronización' : c['name'],
          style: CalendarSurfaces.title(theme.colorScheme.onSurface),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (busy) const LinearProgressIndicator(),
                if (status != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(status!),
                  ),
                if (general) ...[
                  CalendarCard(
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(
                            widget.spaces.offline
                                ? 'Sin conexión'
                                : 'Calendarios disponibles',
                          ),
                          subtitle: Text(
                            '${widget.spaces.calendars.length} calendarios · ${store.pending.length} pendientes · ${store.links.length} vínculos',
                          ),
                        ),
                        SwitchListTile(
                          value: store.enabled,
                          title: const Text('Acceso sin conexión'),
                          subtitle: const Text(
                            'Guarda hasta cuatro ventanas de meses en este dispositivo. La autorización sin red caduca en 24 horas. Los cambios se revisan al reconectar.',
                          ),
                          onChanged: busy
                              ? null
                              : (v) => run(() async {
                                  await store.prefs.setBool(
                                    '${store.prefix}offline',
                                    v,
                                  );
                                  if (!v) await store.clearCache();
                                  status = 'Vuelve a la agenda para actualizar los datos.';
                                }),
                        ),
                      ],
                    ),
                  ),
                  CalendarCard(
                    child: Column(
                      children: [
                        tile('Reconectar y reintentar', Icons.sync, () async {
                          await Spaces.load(store.uid);
                          status = 'Actualización solicitada. Revisa los pendientes.';
                        }),
                        tile(
                          'Reconstruir caché',
                          Icons.cleaning_services,
                          () async {
                            await store.clearCache();
                            status = 'Caché retirada. No se han borrado los cambios pendientes.';
                          },
                        ),
                      ],
                    ),
                  ),
                  for (final key in store.pending)
                    tile(
                      store.read(key)?['issue'] ?? 'Pendiente de envío',
                      Icons.pending_actions,
                      () => pending(key),
                      store.read(key)?['saved'],
                    ),
                  for (final key in store.links)
                    tile(
                      'Desvincular ${store.read(key)?["name"]}',
                      Icons.link_off,
                      () async {
                        if (await confirm(
                          '¿Dejar de enviar cambios?',
                          'Se conservan los eventos compartidos.',
                        )) {
                          await store.prefs.remove(key);
                        }
                      },
                      'Para revisar · ${store.read(key)?["review"] ?? 0}',
                    ),
                ] else ...[
                  CalendarCard(
                    child: Column(
                      children: [
                        tile(
                          'Nombre y color personales',
                          Icons.palette_outlined,
                          style,
                        ),
                        SwitchListTile(
                          value: store.prefs.getBool(alert) ?? false,
                          title: const Text('Avisos en la agenda'),
                          subtitle: const Text(
                            'Cambios de otras personas mientras usas la aplicación.',
                          ),
                          onChanged: busy
                              ? null
                              : (v) => run(() async {
                                  await store.prefs.setBool(alert, v);
                                }),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.spaces.offline)
                    CalendarCard(
                      child: Column(
                        children: [
                          tile('Historial de cambios', Icons.history, history),
                          if (spaceAllows(c, 2))
                            tile('Papelera', Icons.restore_from_trash, trash),
                          if (spaceAllows(c, 1)) ...[
                            tile(
                              'Vincular o revisar un cuadrante',
                              Icons.link,
                              () => share(false),
                              'De este dispositivo al calendario compartido.',
                            ),
                            tile(
                              'Compartir una plantilla',
                              Icons.view_week,
                              () => share(true),
                            ),
                          ],
                          tile(
                            'Plantillas disponibles',
                            Icons.download,
                            patterns,
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
