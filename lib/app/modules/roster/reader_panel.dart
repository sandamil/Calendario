import 'package:material_ui/material_ui.dart';

import '../../../config/theme/calendar_surfaces.dart';

AppBar readerBar(
  BuildContext context,
  String title, {
  bool busy = false,
  List<Widget>? actions,
}) {
  final theme = Theme.of(context);
  return AppBar(
    backgroundColor: CalendarSurfaces.background(
      theme.brightness == Brightness.dark,
    ),
    scrolledUnderElevation: 0,
    centerTitle: true,
    actions: actions,
    leading: IconButton(
      tooltip: 'Cerrar',
      onPressed: busy ? null : () => Navigator.maybePop(context),
      icon: const Icon(Icons.close),
    ),
    title: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        title,
        style: CalendarSurfaces.title(theme.colorScheme.onSurface),
      ),
    ),
  );
}

class ReaderPanel extends StatelessWidget {
  const ReaderPanel(this.label, this.children, {super.key, this.step});
  final String label;
  final int? step;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = CalendarSurfaces.accent(dark);
    final duration = CalendarSurfaces.motion(context);
    final card = Material(
      color: CalendarSurfaces.panel(dark),
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              children: [
                if (step != null) ...[
                  CircleAvatar(
                    radius: 13,
                    backgroundColor: accent.withValues(alpha: .13),
                    foregroundColor: accent,
                    child: Text(
                      '$step',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                ],
                Expanded(
                  child: Text(
                    label,
                    style: CalendarSurfaces.title(
                      theme.colorScheme.onSurface,
                      16,
                    ),
                  ),
                ),
              ],
            ),
            ...children,
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: duration == Duration.zero
          ? card
          : TweenAnimationBuilder<double>(
              duration: duration,
              curve: Curves.easeOutCubic,
              tween: Tween(begin: 0, end: 1),
              child: card,
              builder: (_, v, child) => Transform.translate(
                offset: Offset(0, 10 * (1 - v)),
                child: Opacity(opacity: v, child: child),
              ),
            ),
    );
  }
}
