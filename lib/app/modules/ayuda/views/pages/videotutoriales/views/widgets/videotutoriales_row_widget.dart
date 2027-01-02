import 'package:calendario2/app/components/calendar_page.dart';
import 'package:calendario2/app/modules/ayuda/views/pages/videotutoriales/views/widgets/youtube_thumbnail.dart';
import 'package:material_ui/material_ui.dart';

class VideotutorialesRowWidget extends StatelessWidget {
  final String title;
  final String subtitle;
  final String id;
  final VoidCallback onTap;
  const VideotutorialesRowWidget({
    super.key,
    required this.title,
    required this.subtitle,
    required this.id,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: CalendarSurfaces.title(
                Theme.of(context).colorScheme.onSurface,
                16,
              ),
            ),
            const SizedBox(height: 5),
            Text(subtitle),
            const SizedBox(height: 10),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: YouTubeThumbnail(id: id),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
