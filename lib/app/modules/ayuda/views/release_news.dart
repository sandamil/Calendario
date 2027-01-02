import 'package:calendario2/app/components/calendar_page.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../wiki/wiki_screen.dart';

/// Increment only when the release includes a new announcement.
abstract final class ReleaseNews {
  static const edition = 2;
  static const _key = 'calendar.news.read';
  static bool _showing = false;

  static Future<void> check(
    BuildContext context, {
    required bool firstVisit,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getInt(_key) ?? 0) >= edition || !context.mounted) return;
      if (!firstVisit) {
        if (_showing || ModalRoute.of(context)?.isCurrent != true) return;
        await show(context);
      }
      await prefs.setInt(_key, edition);
    } catch (error) {
      debugPrint('Novedades no disponibles: $error');
    }
  }

  static Future<void> show(BuildContext context) async {
    if (_showing) return;
    _showing = true;
    try {
      final more = await showDialog<bool>(
        context: context,
        builder: (ctx) => CalendarPage(
          child: AlertDialog(
            scrollable: true,
            icon: const Icon(Icons.campaign_outlined),
            title: const Text('Novedades de Calendario'),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (title, body) in [
                  (
                    'Mis calendarios',
                    'Combina Trabajo, Personal y Familia en una agenda. Decide quién puede ver o editar cada calendario.',
                  ),
                  (
                    'Registro abierto',
                    'Crea tu cuenta sin códigos ni puntos. Las recompensas siguen siendo opcionales.',
                  ),
                  (
                    'Copias de seguridad',
                    'Revisa los cambios antes de restaurar y recupera el estado anterior desde Backup.',
                  ),
                  if (!kIsWeb &&
                      defaultTargetPlatform == TargetPlatform.android)
                    (
                      'Avisos y widgets en Android',
                      'Consulta tus recordatorios y abre fechas y notas desde los widgets. Hemos corregido el fallo que impedía cargarlos.',
                    ),
                ]) ...[
                  Text(title, style: Theme.of(ctx).textTheme.titleSmall),
                  const SizedBox(height: 3),
                  Text(body),
                  const SizedBox(height: 12),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Ver en la Wiki'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Entendido'),
              ),
            ],
          ),
        ),
      );
      if (more == true && context.mounted) openWikiEntry(context, 'novedades');
    } finally {
      _showing = false;
    }
  }
}
