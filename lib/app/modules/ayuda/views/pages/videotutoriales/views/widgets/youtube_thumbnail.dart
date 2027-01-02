import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class YouTubeThumbnail extends StatelessWidget {
  const YouTubeThumbnail({super.key, required this.id});
  final String id;

  String get imageUrl => 'https://img.youtube.com/vi/$id/hqdefault.jpg';

  @override
  Widget build(BuildContext context) {
    void handlePressed() => context.push('/videotutoriales/$id');
    return Semantics(
      label: 'Reproducir vídeo',
      button: true,
      child: InkWell(
        onTap: handlePressed,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
            const Center(
              child: CircleAvatar(
                radius: 25,
                backgroundColor: Colors.black54,
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
