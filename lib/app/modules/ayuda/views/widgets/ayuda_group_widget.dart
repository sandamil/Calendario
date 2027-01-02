import 'package:calendario2/app/components/calendar_page.dart';
import 'package:material_ui/material_ui.dart';

class SettingsGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SettingsGroup({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(5, 12, 5, 8),
          child: Text(
            title,
            style: CalendarSurfaces.title(
              theme.colorScheme.onSurface.withValues(alpha: .76),
              15,
            ),
          ),
        ),
        CalendarCard(
          child: Column(
            children: [
              for (final (index, row) in children.indexed) ...[
                if (index > 0)
                  CalendarSurfaces.divider(theme.colorScheme.onSurface),
                row,
              ],
            ],
          ),
        ),
      ],
    );
  }
}
