import 'package:material_ui/material_ui.dart';

import '../../../../config/theme/calendar_surfaces.dart';

class SpaceTabs extends StatelessWidget {
  const SpaceTabs({super.key, required this.people, required this.select});
  final bool people;
  final ValueChanged<bool> select;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = theme.colorScheme.onSurface;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: ink.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                alignment: people
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                duration: CalendarSurfaces.motion(context),
                curve: Curves.easeOutCubic,
                child: FractionallySizedBox(
                  widthFactor: .5,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: CalendarSurfaces.panel(dark),
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x10000000),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tab in [false, true])
                    Expanded(
                      child: Semantics(
                        selected: tab == people,
                        button: true,
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(11),
                            onTap: () => select(tab),
                            child: Container(
                              alignment: Alignment.center,
                              constraints: const BoxConstraints(minHeight: 44),
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 3,
                              ),
                              child: Text(
                                tab ? 'Personas y grupos' : 'Calendarios',
                                textAlign: TextAlign.center,
                                style: CalendarSurfaces.title(
                                  tab == people
                                      ? CalendarSurfaces.accent(dark)
                                      : ink.withValues(alpha: .74),
                                  14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
