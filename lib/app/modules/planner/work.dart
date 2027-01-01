part of 'planner.dart';

extension _Work on _Planner {
  Json? config(String kind) =>
      records.where((r) => r['kind'] == kind).lastOrNull;
  Future<void> setConfig(String kind, Json data) => persist([
    ...records.where((r) => r['kind'] != kind),
    {'kind': kind, ...data},
  ]);
  Future<List<String>?> ask(
    String title,
    List<String> fields, {
    List<String> initial = const [],
    bool secret = false,
    bool lines = false,
  }) async {
    final values = List.generate(
      fields.length,
      (i) => i < initial.length ? initial[i] : '',
    );
    return showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < fields.length; i++)
              TextFormField(
                initialValue: values[i],
                obscureText: secret,
                autocorrect: !secret,
                enableSuggestions: !secret,
                maxLines: lines ? 6 : 1,
                decoration: InputDecoration(labelText: fields[i]),
                onChanged: (v) => values[i] = v,
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, values),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  Future<void> openRecord(Entry e) async {
    final record = records.where((r) => r['id'] == e.recordId).firstOrNull;
    if (record == null) return;
    const one = 'Editar solo esta fecha',
        future = 'Editar esta y las siguientes';
    final choice = await choose(
      [
        e.name,
        label(e.date),
        e.start,
        e.detail,
      ].where((s) => s.isNotEmpty).join(' · '),
      [
        if (record['kind'] == 'series') ...[one, future],
        'Ver en ${record['kind'] == 'leave' ? sections[4] : sections[7]}',
        'Cerrar',
      ],
    );
    if (!mounted || choice == null || choice == 'Cerrar') return;
    if (choice != one && choice != future) {
      go(record['kind'] == 'leave' ? 4 : 7);
      return;
    }
    final value = await ask('Editar serie', ['Nombre'], initial: [e.name]);
    if (value == null ||
        !mounted ||
        value.first.trim().isEmpty ||
        value.first.trim() == e.name) {
      return;
    }
    if (!records.contains(record)) {
      throw const FormatException(
        'Se ha actualizado la agenda. Vuelve a abrir la serie.',
      );
    }
    final dates = (record['dates'] as List).cast<String>();
    final day = iso(e.date);
    bool edit(String d) => choice == one ? d == day : d.compareTo(day) >= 0;
    final keep = dates.where((d) => !edit(d)).toList();
    await persist([
      for (final r in records)
        if (r != record) r else if (keep.isNotEmpty) {...record, 'dates': keep},
      {
        ...record,
        'id': eventKey(),
        'name': value.first.trim(),
        'dates': dates.where(edit).toList(),
        'created': DateTime.now().toIso8601String(),
      },
    ]);
  }

  Future<DateTimeRange?> period() => showDateRangePicker(
    context: context,
    firstDate: DateTime(year),
    lastDate: DateTime(year, 12, 31),
    helpText: 'Elige inicio y fin',
  );
  Widget saved(Json r) => ListTile(
    title: Text(r['name'] ?? ''),
    subtitle: Text(
      (r['dates'] as List?)?.join(' · ') ?? r['created'] ?? '',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: IconButton(
      tooltip: 'Quitar del planificador',
      icon: const Icon(Icons.remove_circle_outline),
      onPressed: () => run(() async {
        final ok = await ask('¿Quitar ${r['name']} del planificador?', []);
        if (ok != null) {
          await persist(records.where((e) => e['id'] != r['id']).toList());
        }
      }),
    ),
  );
  List<Widget> work() {
    final cfg = config('work$year');
    final target = cfg?['hours'] ?? 1760;
    final data = items
        .where(
          (e) =>
              e.shift &&
              e.date.year == year &&
              e.date.isBefore(DateTime(now.year, now.month, now.day + 1)),
        )
        .toList();
    final hours = data.fold<int>(0, (s, e) => s + e.minutes) / 60;
    final nights = data.fold<int>(0, (sum, e) => sum + e.nightMinutes) / 60;
    final weekends = data.where((e) => e.weekend && e.minutes > 0).length;
    final holidays = items
        .where((e) => e.holiday)
        .map((e) => midnight(e.date))
        .toSet();
    final special = data
        .where((e) => e.minutes > 0 && holidays.contains(midnight(e.date)))
        .length;
    final types = ['Vacaciones', 'Asuntos propios', 'Compensatorios'];
    final limits = [
      cfg?['days'] ?? 30,
      cfg?['personal'] ?? 6,
      cfg?['comp'] ?? 0,
    ];
    final leave = records.where(
      (r) => r['kind'] == 'leave' && r['year'] == year,
    );
    return [
      heading('Horas según turnos hasta hoy'),
      Text(
        '${nights.toStringAsFixed(1)} h entre 22:00 y 06:00 · $weekends turnos iniciados en fin de semana · $special en festivo visible',
      ),
      if (hours > target)
        Text(
          'Sobre el objetivo anual · ${(hours - target).toStringAsFixed(1)} h',
        ),
      Text(
        '${hours.toStringAsFixed(1)} / $target h',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      LinearProgressIndicator(value: (hours / target).clamp(0, 1).toDouble()),
      Text(
        'Balance frente al objetivo anual  ${(hours - target).toStringAsFixed(1)} h',
      ),
      const Text(
        'Suma turnos visibles, incluso si coinciden. El objetivo es configurable.',
      ),
      action(
        'Editar objetivos',
        Icons.tune,
        () => run(() async {
          final v = await ask(
            'Objetivos de $year',
            ['Horas anuales', ...types],
            initial: ['$target', ...limits.map((v) => '$v')],
          );
          if (v == null) return;
          final ns = v.map(int.parse).toList();
          if (ns[0] <= 0 || ns.any((v) => v < 0)) {
            throw const FormatException('Revisa los valores.');
          }
          await setConfig('work$year', {
            'hours': ns[0],
            'days': ns[1],
            'personal': ns[2],
            'comp': ns[3],
          });
        }),
      ),
      heading('Días disponibles'),
      for (var i = 0; i < types.length; i++)
        ListTile(
          title: Text(types[i]),
          subtitle: Text('Asignados · ${limits[i]}'),
          trailing: Text(
            '${limits[i] - leave.where((e) => e['name'] == types[i]).expand((e) => e['dates'] as List).toSet().length} días',
          ),
          onTap: () => run(() async {
            final dates = await period();
            if (dates == null || !mounted) return;
            final mode = await choose('Contar días', [
              'Naturales',
              'Lunes a viernes',
              'Laborables sin festivos',
            ]);
            if (mode == null) return;
            final holidays = items
                .where((e) => e.group == 'Festivos')
                .map((e) => iso(e.date))
                .toSet();
            if (mode == 'Laborables sin festivos' && holidays.isEmpty) {
              throw const FormatException('Primero actualiza los festivos.');
            }
            final days = generateDates(
              dates.start,
              dates.end,
              mode == 'Naturales' ? '1' : 'laborables',
              mode == 'Laborables sin festivos' ? holidays : {},
            ).map(iso).toList();
            if (days.isEmpty ||
                leave.any((e) => (e['dates'] as List).any(days.contains))) {
              throw const FormatException(
                'No hay días disponibles o se solapan con otro permiso.',
              );
            }
            await add({
              'kind': 'leave',
              'name': types[i],
              'year': year,
              'dates': days,
            });
          }),
        ),
      const Text(
        'Toca un permiso para registrar fechas. No cambia tus turnos.',
      ),
      ...leave.map(saved),
      heading('Desglose mensual'),
      for (var month = 1; month <= 12; month++)
        ListTile(
          title: Text(
            MaterialLocalizations.of(context)
                .formatMonthYear(DateTime(year, month)),
          ),
          trailing: Text(
            '${(data.where((e) => e.date.month == month).fold<int>(0, (s, e) => s + e.minutes) / 60).toStringAsFixed(1)} h',
          ),
        ),
    ];
  }

  Future<String?> choose(String title, List<String> options) =>
      showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(title),
          children: [
            for (final option in options)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, option),
                child: Text(option),
              ),
          ],
        ),
      );
  List<Widget> compare() {
    final groups =
        items.where((e) => !e.holiday).map((e) => e.group).toSet().toList()
          ..sort();
    final list = items.where((e) => selected.contains(e.group)).toList();
    final base = year == now.year ? midnight(now) : DateTime(year);
    final days = List.generate(
      31,
      (i) => DateTime(year, base.month, base.day + i),
    ).where((d) => d.year == year);
    return [
      heading('Comparar agendas'),
      const Text(
        'Selecciona dos o más grupos. Los huecos se calculan con los datos visibles, sin garantizar disponibilidad.',
      ),
      Wrap(
        spacing: 6,
        children: [
          for (final g in groups)
            FilterChip(
              label: Text(g),
              selected: selected.contains(g),
              onSelected: (v) => update(() {
                if (v) {
                  selected.add(g);
                } else {
                  selected.remove(g);
                }
              }),
            ),
        ],
      ),
      if (selected.intersection(groups.toSet()).length >= 2) ...[
        heading('Próximos 31 días'),
        for (final day in days)
          Builder(
            builder: (ctx) {
              final end = DateTime(day.year, day.month, day.day + 1);
              final active = list.where((e) => e.busy(day, end)).toList();
              final free = [
                for (var h = 8; h < 21; h++)
                  if (!active.any(
                    (e) => e.busy(
                      DateTime(day.year, day.month, day.day, h),
                      DateTime(day.year, day.month, day.day, h + 1),
                    ),
                  ))
                    '$h h',
              ];
              return Card(
                child: ListTile(
                  title: Text(
                    '${label(day)} · ${active.isEmpty ? 'Sin eventos' : '${active.length} eventos'}',
                  ),
                  subtitle: Text(
                    [
                      ...active.map((e) => '${e.group} · ${e.name} ${e.start}'),
                      if (free.isNotEmpty) 'Huecos de 1 h · ${free.join(', ')}',
                    ].join('\n'),
                  ),
                  onTap: () => showDate(day),
                ),
              );
            },
          ),
      ],
    ];
  }

  List<Widget> annual() {
    final sunday = config('layout')?['sun'] == true;
    final days = <String, List<Entry>>{};
    for (final e in items) {
      (days[iso(e.date)] ??= []).add(e);
    }
    return [
      SwitchListTile(
        title: const Text('Empezar en domingo'),
        value: sunday,
        onChanged: (v) => run(() => setConfig('layout', {'sun': v})),
      ),
      LayoutBuilder(
        builder: (ctx, c) {
          final width =
              c.maxWidth / ((c.maxWidth / 310).floor().clamp(1, 4)) - 2;
          return Wrap(
            children: [
              for (var m = 1; m <= 12; m++)
                SizedBox(
                  width: width,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          heading(
                            MaterialLocalizations.of(ctx)
                                .formatMonthYear(DateTime(year, m)),
                          ),
                          for (var week = -1; week < 6; week++)
                            Row(
                              children: [
                                for (var dow = 0; dow < 7; dow++)
                                  Expanded(
                                    child: Builder(
                                      builder: (ctx) {
                                        final day =
                                            week * 7 +
                                            dow +
                                            1 -
                                            (DateTime(year, m).weekday -
                                                    (sunday ? 0 : 1)) %
                                                7;
                                        if (week < 0) {
                                          return Center(
                                            child: Text(
                                              (sunday
                                                  ? 'DLMXJVS'
                                                  : 'LMXJVSD')[dow],
                                            ),
                                          );
                                        }
                                        final date = DateTime(year, m, day);
                                        if (day < 1 || date.month != m) {
                                          return const SizedBox(height: 42);
                                        }
                                        final events = days[iso(date)] ?? [];
                                        final colors = Theme.of(ctx)
                                            .colorScheme;
                                        final bg =
                                            events.any(
                                              (e) => e.group == 'Permisos',
                                            )
                                            ? colors.tertiaryContainer
                                            : events.any((e) => e.shift)
                                            ? colors.primaryContainer
                                            : events.isNotEmpty
                                            ? colors.secondaryContainer
                                            : null;
                                        return Semantics(
                                          label:
                                              '${label(date)}, ${events.length} eventos',
                                          button: true,
                                          child: InkWell(
                                            onTap: () => showDate(date),
                                            child: Container(
                                              height: 42,
                                              margin: const EdgeInsets.all(1),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: bg,
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                                border: iso(now) == iso(date)
                                                    ? Border.all(
                                                        color: colors.primary,
                                                      )
                                                    : null,
                                              ),
                                              child: Text('$day'),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          Text(
                            '${items.where((e) => e.shift && e.date.month == m && e.date.year == year).length} turnos',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ];
  }

  List<Widget> series() => [
    heading('Series locales del planificador'),
    action(
      'Crear serie',
      Icons.repeat,
      () => run(() async {
        final v = await ask('Nueva serie', ['Nombre']);
        if (v == null || v.first.trim().isEmpty || !mounted) return;
        final range = await period();
        if (range == null || !mounted) return;
        final rule = await choose('Repetir', [
          'Cada 14 días',
          'laborables',
          'primer lunes',
          'último viernes',
          'Cada N días',
        ]);
        if (rule == null || !mounted) return;
        final n = rule == 'Cada N días'
            ? (await ask('Intervalo', ['Días']))?.first
            : rule == 'Cada 14 días'
            ? '14'
            : rule;
        if (n == null) return;
        if (rule == 'Cada N días' && (int.tryParse(n) ?? 0) < 1) {
          throw const FormatException('Intervalo no válido');
        }
        final days = generateDates(
          range.start,
          range.end,
          n,
          items
              .where((e) => e.group == 'Festivos' && rule == 'laborables')
              .map((e) => iso(e.date))
              .toSet(),
        );
        if (days.isEmpty) {
          throw const FormatException('No hay fechas en ese intervalo');
        }
        await add({
          'kind': 'series',
          'name': v.first,
          'dates': days.map(iso).toList(),
        });
      }),
    ),
    ...records.where((r) => r['kind'] == 'series').map(saved),
    heading('Calendarios ICS de consulta'),
    const Text(
      'Usa un enlace HTTPS de confianza. Se guardará en este dispositivo. El servidor debe permitir el acceso desde la web.',
    ),
    action(
      'Suscribirme',
      Icons.link,
      () => run(() async {
        final v = await ask('Suscripción', ['Nombre', 'URL HTTPS']);
        if (v == null) return;
        final raw = await fetchIcs(v.last);
        await add({'kind': 'ics', 'name': v.first, 'url': v.last, 'text': raw});
      }),
    ),
    if (records.any((r) => r['kind'] == 'ics'))
      SwitchListTile(
        title: const Text('Actualizar suscripciones cada 6 horas'),
        subtitle: const Text(
          'Mientras el Planificador esté abierto o al regresar.',
        ),
        value: prefs?.getBool('$bucket.feeds') ?? false,
        onChanged: (v) => run(() async {
          await prefs!.setBool('$bucket.feeds', v);
          if (v) await maintenance();
        }),
      ),
    for (final r in records.where((r) => r['kind'] == 'ics')) ...[
      saved(r),
      action(
        'Actualizar ${r['name']}',
        Icons.refresh,
        () => run(() async {
          final text = await fetchIcs(r['url']);
          await persist([
            for (final old in records)
              if (old == r) {...r, 'text': text} else old,
          ]);
        }),
      ),
    ],
  ];
  Future<String> fetchIcs(String url) async {
    final uri = Uri.parse(url.trim());
    if (uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      throw const FormatException('Se requiere HTTPS');
    }
    final client = http.Client();
    try {
      final response = await client
          .send(http.Request('GET', uri)..followRedirects = false)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw const FormatException('No se pudo consultar la agenda.');
      }
      final data = BytesBuilder();
      await for (final part in response.stream.timeout(
        const Duration(seconds: 12),
      )) {
        if (data.length + part.length > 1000000) {
          throw const FormatException('El calendario supera 1 MB.');
        }
        data.add(part);
      }
      final text = utf8.decode(data.takeBytes());
      final tasks = IcsService.importTasks(text);
      if (tasks.isEmpty || tasks.length > 1000) {
        throw const FormatException('Se requieren de 1 a 1000 eventos válidos');
      }
      return text;
    } finally {
      client.close();
    }
  }
}
