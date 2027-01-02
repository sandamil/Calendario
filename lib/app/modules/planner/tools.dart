part of 'planner.dart';

const serverEnabled = plannerCloud;

extension _Tools on _Planner {
  Future<void> syncNow() async {
    final user = uid;
    final sync = SupabaseSyncService.instance;
    if (!supabaseInitialized || sync.currentUser == null) {
      toast('Inicia sesión en Mis calendarios.');
      return;
    }
    if (await sync.currentGroup() == null) {
      if (!mounted || user != uid) return;
      ref.invalidate(spacesProvider);
      await ref.read(spacesProvider.future);
      if (!mounted || user != uid) return;
      await load();
      toast(
        'Calendarios actualizados. No hay un grupo de sincronización vinculado.',
      );
      return;
    } else {
      if (!mounted || user != uid) return;
      final r = await sync.sync(forcePull: true);
      if (!mounted || user != uid) return;
      ref.invalidate(queueCounts);
      if (r.conflicts.isNotEmpty) {
        toast(
          'Conflictos pendientes · ${r.conflicts.length}. Revisa Mis calendarios.',
        );
        return;
      }
    }
    ref.invalidate(spacesProvider);
    await ref.read(spacesProvider.future);
    if (!mounted || user != uid) return;
    await prefs!.setString(
      '$bucket.lastSync',
      DateTime.now().toIso8601String(),
    );
    await load();
  }

  Future<String?> password() async {
    final answer = await ask('Contraseña de la copia', [
      'Mínimo 12 caracteres',
    ], secret: true);
    if (answer == null) return null;
    if (answer.first.length < 12) {
      throw const FormatException('Usa al menos 12 caracteres.');
    }
    return answer.first;
  }

  Future<void> maintenance() async {
    if (account != uid || prefs == null) return;
    final user = uid;
    try {
      await syncPlan();
    } catch (_) {
      toast('Planificador pendiente de sincronización.');
    }
    if (!mounted || user != uid) return;
    try {
      await refreshAlarms();
    } catch (_) {
      toast('Avisos pendientes de actualizar.');
    }
    if (!mounted || user != uid) return;
    final today = iso(DateTime.now());
    if (serverEnabled &&
        sessionKey != null &&
        prefs!.getString('$bucket.lastCopy') != today) {
      await backup(true, unlocked: sessionKey);
      if (uid != user || !mounted) return;
      await prefs!.setString('$bucket.lastCopy', today);
    }
    if (prefs!.getBool('$bucket.feeds') != true) return;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    if (stamp - (prefs!.getInt('$bucket.checked') ?? 0) < 21600000) return;
    await prefs!.setInt('$bucket.checked', stamp);
    final next = [...records];
    for (final r in records.where((r) => r['kind'] == 'ics')) {
      if (!mounted || uid != user) return;
      try {
        final text = await fetchIcs(r['url']);
        next[next.indexOf(r)] = {...r, 'text': text};
      } catch (_) {
        toast('Se conserva la versión anterior de ${r["name"]}.');
      }
    }
    if (mounted &&
        user == uid &&
        jsonEncode(next) != snapshot &&
        next.isNotEmpty) {
      await persist(next);
    }
  }

  Future<void> backup(bool cloud, {String? unlocked}) async {
    final key = unlocked ?? await password();
    if (key == null) return;
    final user = uid;
    final raw = await AppBackupService.createBackupJson();
    AppBackupService.decodeAndValidateBackup(raw);
    final data = await Vault.seal(raw, key);
    if (await Vault.open(data, key) != raw) {
      throw const FormatException('No se pudo verificar la copia cifrada');
    }
    if (uid != user) return;
    if (cloud) {
      if (!serverEnabled || uid == 'local') return;
      await Spaces.client.from('planner_vault').insert({
        'owner_id': uid,
        'ciphertext': data,
      });
      if (user == uid) {
        await prefs!.setString('$bucket.lastVerified', iso(DateTime.now()));
      }
      toast('Copia cifrada guardada en tu cuenta.');
    } else {
      final saved = await PlatformFiles.saveJson(
        bytes: utf8.encode(data),
        fileName: 'agenda-${DateTime.now().millisecondsSinceEpoch}.json',
        dialogTitle: 'Copia cifrada',
      );
      if (saved && uid == user) {
        await prefs!.setString('$bucket.lastVerified', iso(DateTime.now()));
      }
    }
  }

  Future<void> decrypt(String data) async {
    final key = await password();
    if (key == null) return;
    final raw = await Vault.open(data, key);
    final backup = AppBackupService.decodeAndValidateBackup(raw);
    if (!mounted) return;
    final selection = await choose('Exportar copia descifrada', [
      'Agenda completa',
      'Notas en ICS',
      'Turnos en JSON',
    ]);
    if (selection == null) return;
    final body = backup['data'];
    final output = selection == 'Agenda completa'
        ? raw
        : selection == 'Notas en ICS'
        ? IcsService.exportTasks([
            for (final row in body['notes']['Notas']) Task.fromMap(row),
          ])
        : jsonEncode(body['calendar']['Cuadrante']);
    await PlatformFiles.saveJson(
      bytes: utf8.encode(output),
      fileName:
          'agenda-${DateTime.now().millisecondsSinceEpoch}.${selection == 'Notas en ICS' ? 'ics' : 'json'}',
      dialogTitle: 'Guardar archivo sin cifrar',
      mimeType: selection == 'Notas en ICS'
          ? 'text/calendar'
          : 'application/json',
    );
  }

  List<Widget> connection() => [
    heading('Sincronización'),
    ListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Cola local de cambios'),
      subtitle: Text(
        ref
            .watch(queueCounts)
            .when(
              data: (n) =>
                  '${n.first} turnos · ${n.last} notas. Solo se envían los datos vinculados.',
              error: (_, _) => 'No se pudo consultar la cola',
              loading: () => 'Consultando…',
            ),
      ),
      trailing: IconButton(
        tooltip: 'Actualizar recuento',
        onPressed: () => ref.invalidate(queueCounts),
        icon: const Icon(Icons.refresh),
      ),
    ),
    Text(
      uid == 'local'
          ? 'Agenda local'
          : ref.watch(spacesProvider).hasError
          ? 'No se pudo actualizar la nube'
          : 'Cuenta iniciada',
    ),
    if (prefs!.containsKey('$bucket.lastSync'))
      Text(
        'Última solicitud · ${prefs!.getString('$bucket.lastSync')!.split('.').first.replaceFirst('T', ' ')}',
      ),
    Wrap(
      spacing: 8,
      children: [
        action(
          'Mis calendarios',
          Icons.group,
          () => context.push('/sincronizacion'),
        ),
        action('Sincronizar', Icons.sync, () => run(syncNow)),
      ],
    ),
    SwitchListTile(
      value: prefs!.getBool('$bucket.auto') ?? false,
      onChanged: (v) async {
        await prefs!.setBool('$bucket.auto', v);
        update(() {});
      },
      title: const Text('Reintentar al volver al planificador'),
      subtitle: const Text(
        'Solo para la cuenta vinculada. Respeta los conflictos pendientes.',
      ),
    ),
    if (serverEnabled && uid != 'local') ...[
      SwitchListTile(
        title: const Text('Sincronizar mi Planificador'),
        subtitle: const Text(
          'Guarda en tu cuenta las series, permisos, historial, ajustes, adjuntos y enlaces ICS privados. Se transfieren sin el cifrado adicional de las copias. Desactivar detiene la sincronización y conserva ambas versiones.',
        ),
        value: prefs!.getBool('$bucket.plan') ?? false,
        onChanged: (v) => run(() async {
          await prefs!.setBool('$bucket.plan', v);
          if (v) await syncPlan(interactive: true);
        }),
      ),
      if (prefs!.getBool('$bucket.plan') == true)
        action(
          'Revisar y sincronizar Planificador',
          Icons.sync,
          () => run(() => syncPlan(interactive: true)),
        ),
    ],
    heading('Copias cifradas'),
    Text(
      'Última copia verificada antes de enviar o exportar en este dispositivo · ${prefs!.getString('$bucket.lastVerified') ?? 'Sin registro'}',
    ),
    if (DateTime.tryParse(prefs!.getString('$bucket.lastVerified') ?? '')
            ?.isAfter(DateTime(now.year, now.month, now.day - 7)) !=
        true)
      const Text(
        'Conviene guardar una copia externa y comprobar que puedes abrirla.',
      ),
    const Text(
      'Incluyen la copia general de notas y turnos. No incluyen adjuntos, papelera ni preferencias del planificador. Guarda la contraseña por separado. Sin ella no podrás abrir la copia.',
    ),
    action(
      'Guardar copia cifrada',
      Icons.lock_outline,
      () => run(() => backup(false)),
    ),
    action(
      'Descifrar y exportar',
      Icons.lock_open,
      () => run(() async {
        final bytes = await PlatformFiles.pickJson();
        if (bytes != null) await decrypt(utf8.decode(bytes));
      }),
    ),
    action(
      'Restaurar JSON completo',
      Icons.restore,
      () => context.push('/backup'),
    ),
    if (serverEnabled && uid != 'local') ...[
      SwitchListTile(
        title: const Text('Copia diaria durante esta sesión'),
        subtitle: const Text(
          'Se comprueba cada hora y al volver. Al cerrar el Planificador se olvida la clave.',
        ),
        value: sessionKey != null,
        onChanged: (value) => run(() async {
          final user = uid;
          final key = value ? await password() : null;
          if (!mounted || uid != user) return;
          update(() => sessionKey = key);
          if (key != null) await maintenance();
        }),
      ),
      action(
        'Copiar a mi nube',
        Icons.cloud_upload_outlined,
        () => run(() => backup(true)),
      ),
      action(
        'Historial de copias',
        Icons.history,
        () => run(() async {
          final versions = await Spaces.client
              .from('planner_vault')
              .select('id,created_at')
              .eq('owner_id', uid)
              .order('created_at', ascending: false)
              .limit(30);
          if (!mounted || versions.isEmpty) {
            toast('Sin copias disponibles');
            return;
          }
          final value = await choose(
            'Mis copias · máximo 30 versiones y 32 MB',
            [for (final v in versions) v['created_at']],
          );
          if (value == null) return;
          final op = await choose(value, [
            'Descargar y descifrar',
            'Eliminar esta copia',
            'Cancelar',
          ]);
          if (op == null || op == 'Cancelar' || !mounted) return;
          if (op == 'Eliminar esta copia') {
            if (await choose(
                  '¿Eliminar definitivamente esta copia de la nube?',
                  ['Cancelar', 'Eliminar'],
                ) !=
                'Eliminar') {
              return;
            }
            await Spaces.client
                .from('planner_vault')
                .delete()
                .eq('owner_id', uid)
                .eq(
                  'id',
                  versions.firstWhere((v) => v['created_at'] == value)['id'],
                );
            toast('Copia eliminada.');
            return;
          }
          final item = await Spaces.client
              .from('planner_vault')
              .select('ciphertext')
              .eq(
                'id',
                versions.firstWhere((v) => v['created_at'] == value)['id'],
              )
              .single();
          if (mounted) await decrypt(item['ciphertext']);
        }),
      ),
    ],
  ];
  List<Widget> notifications() {
    final upcoming = items
        .where(
          (e) =>
              !e.done &&
              (e.begin ?? e.date).isAfter(now) &&
              (e.begin ?? e.date).isBefore(now.add(const Duration(days: 7))),
        )
        .toList();
    return [
      if (AndroidCalendar.instance.enabled) ...[
        heading('Avisos y widgets de Android'),
        const Text(
          'Algunas series preparan hasta 16 avisos. Abre la app periódicamente para renovarlos.',
        ),
        action(
          'Revisar avisos y widgets',
          Icons.refresh,
          () => run(() async {
            final android = AndroidCalendar.instance;
            android.refresh();
            await android.recover();
            final pending = await NotificacionesService.instance.pendientes();
            if (mounted) {
              await showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Avisos de Android'),
                  content: Text(
                    'Solicitudes programadas en la app: ${pending.length}. Una misma serie puede tener varias. Se ha solicitado actualizar los widgets.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cerrar'),
                    ),
                  ],
                ),
              );
            }
          }),
        ),
      ],
      heading('Resumen de avisos'),
      Text(
        '${upcoming.where((e) => e.shift).length} turnos · ${upcoming.where((e) => e.reminder != null).length} eventos con recordatorio en los próximos siete días',
      ),
      if (issues.isNotEmpty)
        action('Revisar conexión', Icons.sync_problem, () => go(2)),
      heading('Próximos siete días'),
      if (kIsWeb && uid != 'local') ...[
        const Text(
          'Activa los avisos en Ajustes. Se enviarán los horarios de hasta 64 avisos para siete días. Citas y turnos 15 minutos antes, eventos y festivos a las 9. Silencio de 22 a 8 para estos recordatorios. Se renuevan al abrir el Planificador.',
        ),
        SwitchListTile(
          title: const Text('Aviso diario para revisar la agenda a las 8'),
          value: prefs!.getBool('$bucket.digest') ?? false,
          onChanged: (v) => run(() async {
            await prefs!.setBool('$bucket.digest', v);
            await refreshAlarms();
          }),
        ),
        for (final clear in [false, true])
          action(
            clear ? 'Cancelar avisos de agenda' : 'Programar y renovar avisos',
            Icons.alarm,
            () => run(() => refreshAlarms(clear: clear, manual: true)),
          ),
      ],
      action(
        'Ajustes de avisos',
        Icons.settings,
        () => context.push('/ajustes'),
      ),
      if (upcoming.isEmpty)
        const Text('Sin eventos próximos en el año consultado.'),
      for (final day
          in (upcoming.map((e) => midnight(e.begin ?? e.date)).toSet().toList()
            ..sort())) ...[
        heading(label(day)),
        ...upcoming.where((e) => midnight(e.begin ?? e.date) == day).map(tile),
      ],
      heading('Registro local'),
      for (final r in records.reversed.where((e) => e['created'] != null))
        ListTile(
          title: Text(r['name'] ?? r['kind']),
          subtitle: Text(
            r['created'].toString().split('.').first.replaceFirst('T', ' '),
          ),
        ),
    ];
  }

  List<Widget> exchanges() => [
    heading('Intercambio de turnos'),
    const Text(
      'Los dos turnos deben pertenecer al mismo calendario. El intercambio mueve las fechas, no modifica las horas.',
    ),
    action(
      'Intercambiar dos turnos locales',
      Icons.swap_vert,
      () => run(() async {
        final one = await chooseShift(shifts);
        if (one == null || !mounted) return;
        final other = await chooseShift(
          shifts
              .where(
                (s) =>
                    s.cuadranteName == one.cuadranteName &&
                    s.dateTime != one.dateTime,
              )
              .toList(),
        );
        if (other == null || !mounted) return;
        final a = CuadranteDay.fromMap(one.toMap())..dateTime = other.dateTime;
        final b = CuadranteDay.fromMap(other.toMap())..dateTime = one.dateTime;
        final ok = await ask(
          '¿Intercambiar ${one.title} del ${label(one.dateTime!)} y ${other.title} del ${label(other.dateTime!)}?',
          [],
        );
        if (ok == null || !mounted) return;
        if (!await confirmShiftBatchConflicts(
          context,
          candidates: [a, b],
          existing: shifts.where((e) => e.id != one.id && e.id != other.id),
        )) {
          return;
        }
        await CalendarioDB.db.swapCuadranteItemDates(one.id!, other.id!);
        SyncEvents.instance.notify();
        await add({
          'kind': 'history',
          'name':
              '${one.title} ↔ ${other.title} · ${label(one.dateTime!)} / ${label(other.dateTime!)}',
        });
      }),
    ),
    if (serverEnabled && uid != 'local') ...[
      action('Pedir cambio en línea', Icons.group, () => run(requestSwap)),
      action('Solicitudes e historial', Icons.history, () => run(reviewSwaps)),
    ],
    ...records.reversed
        .where((r) => r['kind'] == 'history')
        .map((e) => ListTile(title: Text(e['name']))),
  ];
  Future<CuadranteDay?> chooseShift(List<CuadranteDay> values) async {
    if (values.isEmpty) {
      toast('No hay otro turno disponible.');
      return null;
    }
    values = [...values]..sort((a, b) => a.dateTime!.compareTo(b.dateTime!));
    return showDialog<CuadranteDay>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elige un turno'),
        content: SizedBox(
          width: 400,
          height: 400,
          child: ListView.builder(
            itemCount: values.length,
            itemBuilder: (_, i) {
              final t = values[i];
              return ListTile(
                title: Text('${label(t.dateTime!)} · ${t.title}'),
                subtitle: Text(
                  '${t.cuadranteName} · ${t.startHour} – ${t.endHour}',
                ),
                onTap: () => Navigator.pop(ctx, t),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> requestSwap() async {
    final s = ref.read(activeSpacesProvider);
    if (s == null) return;
    final events = remote
        .where((e) => !e.note && e.calendar['level'] >= 2)
        .toList();
    String display(CloudEvent e) =>
        "${e.day} · ${e.title} · ${e.time} · ${e.calendar['name']} · ${events.indexOf(e) + 1}";
    if (events.isEmpty) {
      toast('No hay turnos en línea editables.');
      return;
    }
    final first = await choose('Primer turno', events.map(display).toList());
    if (first == null || !mounted) return;
    final a = events.firstWhere((e) => display(e) == first);
    final second = await choose(
      'Segundo turno',
      events
          .where((e) => e.calendar['id'] == a.calendar['id'] && e.day != a.day)
          .map(display)
          .toList(),
    );
    if (second == null || !mounted) return;
    final b = events.firstWhere((e) => display(e) == second);
    final people = s.audiences
        .where(
          (v) =>
              v['account'] != null &&
              v['account'] != uid &&
              effective(a.calendar, v, s.audiences) >= 2,
        )
        .toList();
    if (people.isEmpty) {
      toast('No hay contactos con permiso de edición.');
      return;
    }
    final who = await choose('Enviar solicitud a', [
      for (final p in people) "${p['name']} · ${people.indexOf(p) + 1}",
    ]);
    if (who == null) return;
    final target = people[int.parse(who.split(' · ').last) - 1];
    await Spaces.client.rpc(
      'planner_request',
      params: {
        'cid': a.calendar['id'],
        'recipient': target['account'],
        'a': a.row['sync_key'],
        'b': b.row['sync_key'],
        'ra': a.row['revision'],
        'rb': b.row['revision'],
      },
    );
    toast('Solicitud enviada');
  }

  Future<void> reviewSwaps() async {
    final rows = await Spaces.client
        .from('planner_swaps')
        .select()
        .order('created_at', ascending: false)
        .limit(60);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Solicitudes'),
        children: [
          if (rows.isEmpty) const ListTile(title: Text('Sin solicitudes')),
          for (final r in rows)
            ListTile(
              title: Text(r['summary']),
              subtitle: Text(r['status']),
              onTap: r['status'] != 'pending'
                  ? null
                  : () async {
                      Navigator.pop(ctx);
                      final action = await choose(
                        'Resolver solicitud',
                        r['recipient_id'] == uid
                            ? ['Aceptar', 'Rechazar']
                            : ['Cancelar solicitud'],
                      );
                      if (action == null) return;
                      try {
                        await Spaces.client.rpc(
                          'planner_resolve',
                          params: {
                            'request_id': r['id'],
                            'accept_swap': action == 'Aceptar',
                          },
                        );
                        ref.invalidate(spacesProvider);
                      } catch (_) {
                        toast('Revisa los permisos y las fechas.');
                      }
                    },
            ),
        ],
      ),
    );
  }

  Future<void> importRoster(String initial) async {
    final input = await ask(
      'Fecha, turno, inicio y fin',
      ['Ejemplo 01/03/2027 M 08:00 16:00'],
      initial: [initial],
      lines: true,
    );
    if (input == null || !mounted) return;
    final name = await ask(
      'Nombre del cuadrante',
      ['Cuadrante'],
      initial: ['Importado $year'],
    );
    if (name == null || name.first.trim().isEmpty || !mounted) return;
    final rows = parseRoster(input.first, name.first.trim());
    if (rows.isEmpty) return;
    final existing = await CalendarioDB.db.getCuadranteList();
    final unique = rows
        .where(
          (t) => !existing.any(
            (e) =>
                e.cuadranteName == t.cuadranteName &&
                e.dateTime == t.dateTime &&
                e.startHour == t.startHour &&
                e.endHour == t.endHour,
          ),
        )
        .toList();
    if (unique.isEmpty || !mounted) {
      toast('No hay turnos nuevos');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Revisar ${unique.length} turnos'),
        content: SizedBox(
          width: 420,
          height: 340,
          child: ListView(
            children: [
              for (final t in unique)
                ListTile(
                  title: Text('${label(t.dateTime!)} · ${t.description}'),
                  subtitle: Text('${t.startHour} – ${t.endHour}'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Importar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || account != uid) return;
    if (!await confirmShiftBatchConflicts(
      context,
      candidates: unique,
      existing: existing,
    )) {
      return;
    }
    await CalendarioDB.db.addCuadranteItems(unique);
    SyncEvents.instance.notify();
    await load();
    toast('Turnos importados');
  }

  List<Widget> files() => [
    heading('Importar cuadrante'),
    action(
      'Reconocer tabla y patrón',
      Icons.document_scanner_outlined,
      () => context.push('/reconocer-cuadrante'),
    ),
    const Text(
      'Una fila por turno con fecha, nombre, inicio y fin. Revisa el resultado antes de añadirlo.',
    ),
    action('Pegar texto', Icons.paste, () => run(() => importRoster(''))),
    if (kIsWeb)
      action(
        'Leer foto o PDF',
        Icons.document_scanner_outlined,
        () => run(() async {
          final f = await FilePicker.pickFile(
            type: FileType.custom,
            allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
          );
          if (f == null) return;
          if ((await f.length() ?? 0) > 8000000) {
            throw const FormatException('Máximo 8 MB');
          }
          final bytes = await f.readAsBytes();
          if (bytes.length > 8000000) {
            throw const FormatException('Máximo 8 MB');
          }
          toast(
            'Lectura local en curso. Revisa las fechas y horas antes de importar.',
          );
          final text = await readRoster(
            bytes,
            f.extension?.toLowerCase() == 'pdf',
          ).timeout(const Duration(minutes: 2));
          if (mounted) await importRoster(text);
        }),
      ),
    action(
      'Abrir CSV, TXT o XLSX',
      Icons.upload_file,
      () => run(() async {
        final f = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: ['csv', 'txt', 'xlsx'],
        );
        if (f == null) return;
        if ((await f.length() ?? 0) > 2000000) {
          throw const FormatException('Máximo 2 MB');
        }
        final bytes = await f.readAsBytes();
        if (bytes.length > 2000000) {
          throw const FormatException("Máximo 2 MB");
        }
        final text = f.extension?.toLowerCase() == 'xlsx'
            ? sheetText(bytes)
            : utf8.decode(bytes);
        if (mounted) await importRoster(text);
      }),
    ),
    heading('Adjuntos locales'),
    const Text(
      'Hasta 1 MB por archivo y 4 MB en total. No se envían a otros usuarios.',
    ),
    action(
      'Adjuntar a nota',
      Icons.attachment,
      () => run(() async {
        final list = notes.where((t) => t.syncKey != null).toList();
        if (list.isEmpty) {
          toast('Crea una nota primero');
          return;
        }
        final value = await choose('Nota', [
          for (final t in list) '${list.indexOf(t) + 1} · ${t.title}',
        ]);
        if (value == null) return;
        final note = list[int.parse(value.split(' · ').first) - 1];
        final file = await FilePicker.pickFile(
          type: FileType.custom,
          allowedExtensions: [
            'pdf',
            'png',
            'jpg',
            'jpeg',
            'txt',
            'm4a',
            'mp3',
            'wav',
          ],
        );
        if (file == null) return;
        if ((await file.length() ?? 0) > 1000000) {
          throw const FormatException('Máximo 1 MB');
        }
        final bytes = await file.readAsBytes();
        if (bytes.length > 1000000 ||
            records
                        .where((r) => r['kind'] == 'file')
                        .fold<int>(0, (n, r) => n + (r['size'] as int)) +
                    bytes.length >
                4000000) {
          throw const FormatException('Se ha superado el límite de adjuntos');
        }
        await add({
          'kind': 'file',
          'size': bytes.length,
          'key': note.syncKey,
          'name': file.name,
          'data': base64Encode(bytes),
        });
      }),
    ),
    for (final r in records.where((r) => r['kind'] == 'file')) ...[
      saved(r),
      action(
        'Guardar · ${notes.where((e) => e.syncKey == r['key']).firstOrNull?.title ?? 'Sin nota'}',
        Icons.download,
        () => run(() async {
          await PlatformFiles.saveJson(
            bytes: base64Decode(r['data']),
            fileName: r['name'],
            dialogTitle: 'Guardar archivo',
            mimeType: 'application/octet-stream',
          );
        }),
      ),
    ],
  ];
}

String sheetText(Uint8List bytes, {bool table = false}) {
  final files = ZipDecoder().decodeBytes(bytes);
  if (files.files.fold<int>(0, (n, f) => n + f.size) > 12000000) {
    throw const FormatException('Hoja demasiado grande.');
  }
  String? read(String path) {
    final file = files.findFile(path);
    return file == null ? null : utf8.decode(file.content);
  }

  final dict = read('xl/sharedStrings.xml');
  final strings = dict == null
      ? <String>[]
      : XmlDocument.parse(dict)
            .findAllElements('si')
            .map((e) => e.innerText)
            .toList();
  final sheet = XmlDocument.parse(
    read('xl/worksheets/sheet1.xml') ??
        (throw const FormatException('No se encontró la primera hoja')),
  );
  return sheet
      .findAllElements('row')
      .map((row) {
        final cells = row.findElements('c').toList();
        if (table) {
          final fields = <String>[];
          for (final c in cells) {
            final address = c.getAttribute('r') ?? '';
            var col = 0;
            for (final letter
                in RegExp(r'^[A-Z]+').firstMatch(address)?[0]?.codeUnits ??
                    <int>[]) {
              col = col * 26 + letter - 64;
            }
            if (col > 512) {
              throw const FormatException('Demasiadas columnas');
            }
            while (fields.length < col - 1) {
              fields.add('?');
            }
            final val = c.getElement('v')?.innerText ?? c.innerText;
            fields.add(
              c.getAttribute('t') == 's'
                  ? strings[int.parse(val)]
                  : val.isEmpty
                  ? '?'
                  : val,
            );
          }
          return fields.join('\t');
        }
        return cells.indexed
            .map((pair) {
              final (i, cell) = pair;
              final raw = cell.getElement('v')?.innerText ?? cell.innerText;
              if (cell.getAttribute('t') == 's') return strings[int.parse(raw)];
              final n = double.tryParse(raw);
              if (i == 0 && n != null && n > 36525 && n < 74000) {
                return iso(DateTime.utc(1899, 12, 30 + n.floor()));
              }
              if (i >= 2 && n != null && n >= 0 && n < 1) {
                final mins = (n * 1440).round();
                return '${two(mins ~/ 60)}:${two(mins % 60)}';
              }
              return raw;
            })
            .join(' ');
      })
      .join('\n');
}
