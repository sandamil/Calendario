import 'package:calendario2/app/components/calendar_page.dart';
import 'package:material_ui/material_ui.dart';

class VideotutorialesViewGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const VideotutorialesViewGroup({
    super.key,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            title,
            style: CalendarSurfaces.title(
              Theme.of(context).colorScheme.onSurface,
              18,
            ),
          ),
        ),
        for (final child in children) ...[
          CalendarSurfaces.divider(Theme.of(context).colorScheme.onSurface),
          child,
        ],
      ],
    );
  }
}
