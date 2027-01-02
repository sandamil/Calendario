import 'package:material_ui/material_ui.dart';

import '../../config/theme/calendar_surfaces.dart';

class CalendarCard extends StatelessWidget {
  const CalendarCard({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = CalendarSurfaces.accent(dark);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: CalendarSurfaces.panel(dark),
        borderRadius: BorderRadius.circular(17),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTileTheme(
          data: ExpansionTileThemeData(
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: accent,
            textColor: theme.colorScheme.onSurface,
            expansionAnimationStyle: AnimationStyle(
              duration: CalendarSurfaces.motion(context),
              reverseDuration: CalendarSurfaces.motion(context),
              curve: Curves.easeOutCubic,
            ),
          ),
          child: ListTileTheme(
            data: ListTileThemeData(
              iconColor: accent,
              titleTextStyle: CalendarSurfaces.title(
                theme.colorScheme.onSurface,
                15,
              ),
              subtitleTextStyle: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
              minLeadingWidth: 0,
              horizontalTitleGap: 10,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 3,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class CalendarMark extends StatelessWidget {
  const CalendarMark(this.icon, {this.color, super.key});
  final IconData icon;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final tone =
        color ??
        CalendarSurfaces.accent(
          Theme.of(context).brightness == Brightness.dark,
        );
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: tone, size: 22),
    );
  }
}

/// El hijo conserva el foco, la semántica y el gesto de activación.
class CalendarPress extends StatefulWidget {
  const CalendarPress({super.key, required this.child});
  final Widget child;
  @override
  State<CalendarPress> createState() => _Press();
}

class _Press extends State<CalendarPress> {
  bool pressed = false;
  void reset() {
    if (pressed) setState(() => pressed = false);
  }

  @override
  Widget build(BuildContext context) {
    final motion = CalendarSurfaces.motion(context);
    if (motion == Duration.zero) return widget.child;
    return Listener(
      onPointerDown: (_) => setState(() => pressed = true),
      onPointerUp: (_) => reset(),
      onPointerCancel: (_) => reset(),
      onPointerMove: (event) {
        if (event.delta.distance > 3) reset();
      },
      child: AnimatedScale(
        scale: pressed ? 0.98 : 1,
        duration: pressed ? const Duration(milliseconds: 80) : motion,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class CalendarLoading extends StatelessWidget {
  const CalendarLoading(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: CalendarCard(
        child: ListTile(
          leading: MediaQuery.disableAnimationsOf(context)
              ? const Icon(Icons.hourglass_empty)
              : const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
          title: Semantics(liveRegion: true, child: Text(label)),
        ),
      ),
    ),
  );
}
