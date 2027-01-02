import 'package:calendario2/config/theme/calendar_surfaces.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:calendario2/app/controllers/ads_provider.dart';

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
    const groups = [
      (
        'Organización',
        [
          _MenuItemData(
            'Mis calendarios',
            'Compartir y gestionar permisos',
            Icons.calendar_month_outlined,
            '/sincronizacion',
            0xff3177d6,
          ),
          _MenuItemData(
            'Planificador',
            'Buscar y comparar jornadas',
            Icons.dashboard_outlined,
            '/planificador',
            0xff7357c6,
          ),
          _MenuItemData(
            'Notas',
            'Citas, tareas y recordatorios',
            Icons.sticky_note_2_outlined,
            '/notas',
            0xffb7690a,
          ),
        ],
      ),
      (
        'Turnos y horas',
        [
          _MenuItemData(
            'Cuadrantes',
            'Crear y repetir patrones',
            Icons.grid_view_rounded,
            '/crear-cuadrante',
            0xff168276,
          ),
          _MenuItemData(
            'Tipos de turno',
            'Horarios, colores y avisos',
            Icons.work_history_outlined,
            '/crear-turno',
            0xffce553a,
          ),
          _MenuItemData(
            'Informes',
            'Días y horas trabajadas',
            Icons.bar_chart_rounded,
            '/informes',
            0xff3177d6,
          ),
        ],
      ),
      (
        'Cuenta y ayuda',
        [
          _MenuItemData(
            'Ajustes',
            'Cuenta, aspecto y copias',
            Icons.tune_rounded,
            '/ajustes',
            0xff57657a,
          ),
          if (!kIsWeb)
            _MenuItemData(
              'Recompensas',
              'Ver vídeos y sumar puntos',
              Icons.stars_outlined,
              '/recompensas',
              0xffb7690a,
            ),
          _MenuItemData(
            'Ayuda',
            'Guías, tutoriales y contacto',
            Icons.help_outline_rounded,
            '/ayuda',
            0xff7357c6,
          ),
        ],
      ),
    ];
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = CalendarSurfaces.background(dark);
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Volver al calendario',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => _open(context, '/home'),
        ),
        title: Text('Menú', style: CalendarSurfaces.title(scheme.onSurface)),
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: LayoutBuilder(
              builder: (context, box) {
                final count = groups.fold<int>(0, (n, g) => n + g.$2.length);
                final height = ((box.maxHeight - 136) / count).clamp(
                  54.0,
                  72.0,
                );
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (title, items) in groups) ...[
                        Semantics(
                          header: true,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 12, 0, 7),
                            child: Text(
                              title,
                              style: TextStyle(
                                color: scheme.onSurface.withValues(alpha: .70),
                                fontSize: 14,
                                height: 1.25,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        Material(
                          color: CalendarSurfaces.panel(dark),
                          clipBehavior: Clip.antiAlias,
                          borderRadius: BorderRadius.circular(16),
                          child: Column(
                            children: [
                              for (final item in items) ...[
                                if (item != items.first)
                                  Divider(
                                    height: 1,
                                    thickness: 0.6,
                                    indent: 58,
                                    color: scheme.onSurface.withValues(
                                      alpha: .12,
                                    ),
                                  ),
                                _MenuCard(
                                  item: item,
                                  height: height,
                                  onTap: () => _open(context, item.route),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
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
  const _MenuItemData(
    this.title,
    this.subtitle,
    this.icon,
    this.route,
    this.color,
  );
  final int color;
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
    final accent = Color.lerp(
      Color(item.color),
      Colors.white,
      Theme.of(context).brightness == Brightness.dark ? 0.36 : 0,
    )!;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, color: accent, size: 21),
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
                        fontWeight: FontWeight.w600,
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
                        color: scheme.onSurface.withValues(alpha: .70),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: scheme.onSurface.withValues(alpha: .70),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
