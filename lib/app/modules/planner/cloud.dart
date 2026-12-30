part of 'planner.dart';

extension _Cloud on _Planner {
  Future<void> syncPlan({bool interactive = false}) async {
    if (!serverEnabled ||
        account != uid ||
        uid == 'local' ||
        prefs?.getBool('$bucket.plan') != true) {
      return;
    }
    final user = uid, start = snapshot, key = '$bucket.baseline';
    bool valid() =>
        mounted && user == uid && account == user && snapshot == start;
    final local = start ?? '[]';
    final row = await Spaces.client
        .from('planner_state')
        .select()
        .eq('owner_id', user)
        .maybeSingle();
    if (!valid()) return;
    final remote = (row?['payload'] as String?) ?? '[]';
    String hash(String s) => sha256.convert(utf8.encode(s)).toString();
    var op = row == null
        ? PlanAction.upload
        : planAction(
            prefs!.getString(key),
            hash(local),
            hash(remote),
            firstDevice: start == null,
          );
    if (op == PlanAction.conflict) {
      if (!interactive) {
        toast('Hay dos versiones del Planificador. Revisa Conexión y copias.');
        return;
      }
      final option = await choose(
        'Ambas versiones cambiaron. Antes de reemplazar una, guarda su JSON en un lugar privado.',
        [
          'Exportar dispositivo',
          'Exportar nube',
          'Usar dispositivo en ambos',
          'Usar nube en ambos',
          'Cancelar',
        ],
      );
      if (!valid() || option == null || option == 'Cancelar') return;
      if (option.startsWith('Exportar')) {
        await PlatformFiles.saveJson(
          bytes: utf8.encode(option.endsWith('nube') ? remote : local),
          fileName:
              'planificador-${DateTime.now().millisecondsSinceEpoch}.json',
          dialogTitle: option,
        );
        return;
      }
      if (await choose('Se reemplazará la otra versión completa. ¿Continuar?', [
                'Cancelar',
                'Reemplazar',
              ]) !=
              'Reemplazar' ||
          !valid()) {
        return;
      }
      op = option.contains('nube') ? PlanAction.download : PlanAction.upload;
    }
    if (op == PlanAction.upload) {
      await Spaces.client.rpc(
        'planner_save',
        params: {'expected': row?['revision'] ?? 0, 'body': local},
      );
    } else if (op == PlanAction.download) {
      final incoming = (jsonDecode(remote) as List).cast<Json>();
      await persist(incoming, send: false);
    }
    await prefs!.setString(
      key,
      hash(op == PlanAction.download ? remote : local),
    );
    if (interactive) toast('Planificador sincronizado.');
  }

  Future<void> refreshAlarms({bool clear = false, bool manual = false}) async {
    if (!kIsWeb || uid == 'local' || account != uid) return;
    final key = '$bucket.alarm';
    if (!manual && prefs?.getBool(key) != true) return;
    if (!clear &&
        (year != DateTime.now().year ||
            issues.any((s) => s.contains('incompletos')))) {
      if (manual) toast('Abre el año actual y actualiza los calendarios.');
      return;
    }
    final times = clear
        ? <int>[]
        : reminders(
            items,
            DateTime.now(),
            summary: prefs?.getBool('$bucket.digest') == true,
          );
    final ok = await scheduleAgenda(plannerEndpoint, times);
    if (ok || clear) await prefs!.setBool(key, !clear && ok);
    if (manual) {
      toast(
        ok
            ? 'Avisos programados · ${times.length}'
            : 'Comprueba los avisos en Ajustes.',
      );
    }
  }
}
