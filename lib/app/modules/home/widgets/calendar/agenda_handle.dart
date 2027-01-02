import 'package:material_ui/material_ui.dart';
import 'package:calendario2/config/theme/calendar_surfaces.dart';

class AgendaHandle extends StatelessWidget {
  const AgendaHandle({super.key, required this.controller});
  final DraggableScrollableController controller;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (ctx, _) {
      final expanded = controller.isAttached && controller.size >= .52;
      void move(bool open) {
        if (!controller.isAttached) return;
        final target = open ? 0.82 : 0.23;
        final duration = CalendarSurfaces.motion(ctx);
        if (duration == Duration.zero) {
          controller.jumpTo(target);
        } else {
          controller.animateTo(
            target,
            duration: duration,
            curve: Curves.easeOutCubic,
          );
        }
      }

      return Semantics(
        button: true,
        expanded: expanded,
        label: expanded ? 'Contraer agenda' : 'Expandir agenda',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => move(!expanded),
          onVerticalDragUpdate: (details) {
            if (!controller.isAttached) {
              return;
            }
            final height = controller.sizeToPixels(1);
            if (height > 0) {
              controller.jumpTo(
                (controller.size - details.delta.dy / height).clamp(.18, .82),
              );
            }
          },
          onVerticalDragEnd: (details) {
            if (!controller.isAttached) {
              return;
            }
            final velocity = details.primaryVelocity ?? 0;
            move(velocity.abs() > 350 ? velocity < 0 : controller.size >= .52);
          },
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.onSurface
                      .withValues(alpha: .35),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
