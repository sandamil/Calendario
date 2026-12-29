import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:calendario2/app/controllers/ads_provider.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

class MenuView extends StatelessWidget {
  const MenuView({super.key});

  void _open(BuildContext context, String route) {
    if (route == '/home') {
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(adsProvider.notifier).ensureHomeBanner();
    }
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    const items = <_MenuItemData>[
      _MenuItemData(
        'Mis calendarios',
        'Compartir y gestionar permisos',
        Icons.calendar_month_outlined,
        '/sincronizacion',
      ),
      _MenuItemData(
        'Planificador',
        'Hoy, buscar, comparar y gestionar la jornada',
        Icons.dashboard_outlined,
        '/planificador',
      ),
      _MenuItemData(
        'Notas',
        'Tareas, citas y recordatorios',
        Icons.sticky_note_2_outlined,
        '/notas',
      ),
      _MenuItemData(
        'Cuadrantes',
        'Crear patrones de turnos',
        Icons.grid_view_rounded,
        '/crear-cuadrante',
      ),
      _MenuItemData(
        'Tipos de turno',
        'Horarios, colores y avisos',
        Icons.work_history_outlined,
        '/crear-turno',
      ),
      _MenuItemData(
        'Informes',
        'Días y horas trabajadas',
        Icons.bar_chart_rounded,
        '/informes',
      ),
      if (!kIsWeb)
        _MenuItemData(
          'Recompensas',
          'Ver vídeos y acumular puntos',
          Icons.stars_outlined,
          '/recompensas',
        ),
      _MenuItemData(
        'Ajustes',
        'Cuenta, aspecto y copias',
        Icons.tune_rounded,
        '/ajustes',
      ),
      _MenuItemData(
        'Ayuda',
        'Wiki, tutoriales y contacto',
        Icons.help_outline_rounded,
        '/ayuda',
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver al calendario',
          icon: Icon(Icons.arrow_back_rounded, color: primaryColor, size: 25),
          onPressed: () => _open(context, '/home'),
        ),
        title: const Text('Menú'),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: LayoutBuilder(
              builder: (context, box) {
                final height = ((box.maxHeight - 24) / items.length).clamp(
                  58.0,
                  80.0,
                );
                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
                  children: [
                    Material(
                      color: Theme.of(context).colorScheme.surface,
                      clipBehavior: Clip.antiAlias,
                      borderRadius: BorderRadius.circular(18),
                      child: Column(
                        children: [
                          for (final item in items) ...[
                            if (item != items.first)
                              const Divider(height: 1, indent: 64),
                            _MenuCard(
                              item: item,
                              height: height - 1,
                              onTap: () => _open(context, item.route),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuItemData {
  const _MenuItemData(this.title, this.subtitle, this.icon, this.route);
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}

class _MenuCard extends StatelessWidget {
  final _MenuItemData item;
  final VoidCallback onTap;
  final double height;
  const _MenuCard({
    required this.item,
    required this.onTap,
    required this.height,
  });
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = scheme.brightness == Brightness.dark
        ? primaryColor
        : const Color(0xff9a4900);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.22,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
