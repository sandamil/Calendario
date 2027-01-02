import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;

import 'dart:math' as math;

Uint8List normalisePhoto(Uint8List bytes) {
  final decoder = img.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);
  if (info == null ||
      info.width * info.height > 20000000 ||
      info.width < 20 ||
      info.height < 20) {
    throw const FormatException(
      'Elige una imagen JPG o PNG de hasta 20 megapíxeles.',
    );
  }
  var image = img.bakeOrientation(decoder!.decodeFrame(0)!);
  if (math.max(image.width, image.height) > 2400) {
    image = image.width > image.height
        ? img.copyResize(image, width: 2400)
        : img.copyResize(image, height: 2400);
  }
  return img.encodeJpg(image, quality: 95);
}

Uint8List rectifyPhoto((Uint8List, List<Offset>, int, bool) input) {
  final (bytes, points, turns, contrast) = input;
  final src = img.decodeJpg(bytes)!;
  final image = turns == 0 ? src : img.copyRotate(src, angle: turns * 90);
  img.Point point(int i) => img.Point(
    points[i].dx * (image.width - 1),
    points[i].dy * (image.height - 1),
  );
  double edge(int a, int b) {
    final delta = points[a] - points[b];
    return Offset(delta.dx * image.width, delta.dy * image.height).distance;
  }

  final width = math.max(edge(0, 1), edge(2, 3)).round();
  final height = math.max(edge(1, 2), edge(3, 0)).round();
  if (width < 16 || height < 16) {
    throw const FormatException('Amplía la selección de la tabla.');
  }
  final result = img.copyRectify(
    image,
    toImage: img.Image(width: width, height: height),
    topLeft: point(0),
    topRight: point(1),
    bottomRight: point(2),
    bottomLeft: point(3),
    interpolation: img.Interpolation.linear,
  );
  if (contrast) {
    img.adjustColor(result, contrast: 1.35, saturation: 0);
  }
  return img.encodeJpg(result, quality: 95);
}

class CropRoster extends StatefulWidget {
  const CropRoster(this.bytes, {super.key});
  final Uint8List bytes;
  @override
  State<CropRoster> createState() => _CropRosterState();
}

class _CropRosterState extends State<CropRoster> {
  static const corners = [
    Offset.zero,
    Offset(1, 0),
    Offset(1, 1),
    Offset(0, 1),
  ];
  final points = [...corners];
  int turns = 0;
  bool contrast = true;
  late final size = img.JpegDecoder().startDecode(widget.bytes)!;
  @override
  Widget build(BuildContext context) {
    final ratio = size.width / size.height;
    final valid = List.generate(4, (i) {
      final a = points[(i + 1) % 4] - points[i],
          b = points[(i + 2) % 4] - points[(i + 1) % 4];
      return a.dx * b.dy - a.dy * b.dx > .015;
    }).every((v) => v);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustar foto'),
        actions: [
          IconButton(
            tooltip: 'Girar',
            onPressed: () => setState(() {
              turns = (turns + 1) % 4;
              points.setAll(0, corners);
            }),
            icon: const Icon(Icons.rotate_right),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Arrastra las cuatro esquinas hasta la tabla. Incluye la fila de días y la columna de nombres.',
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: turns.isEven ? ratio : 1 / ratio,
                    child: LayoutBuilder(
                      builder: (_, box) {
                        final w = box.maxWidth, h = box.maxHeight;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: RotatedBox(
                                quarterTurns: turns,
                                child: Image.memory(
                                  widget.bytes,
                                  fit: BoxFit.fill,
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: CustomPaint(painter: _Guide([...points])),
                            ),
                            for (var i = 0; i < 4; i++)
                              Positioned(
                                left: points[i].dx * w - 22,
                                top: points[i].dy * h - 22,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onPanUpdate: (e) => setState(() {
                                    points[i] = Offset(
                                      (points[i].dx + e.delta.dx / w).clamp(
                                        0,
                                        1,
                                      ),
                                      (points[i].dy + e.delta.dy / h).clamp(
                                        0,
                                        1,
                                      ),
                                    );
                                  }),
                                  child: const SizedBox.square(
                                    dimension: 44,
                                    child: Icon(
                                      Icons.adjust,
                                      color: Colors.deepOrange,
                                      size: 30,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            SwitchListTile(
              value: contrast,
              onChanged: (v) => setState(() => contrast = v),
              title: const Text('Aumentar contraste al leer'),
            ),
            FilledButton(
              onPressed: valid
                  ? () => Navigator.pop(context, (
                      widget.bytes,
                      points,
                      turns,
                      contrast,
                    ))
                  : null,
              child: const Text('Leer tabla'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _Guide extends CustomPainter {
  final List<Offset> points;
  _Guide(this.points);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()..addPolygon([
        for (final p in points) Offset(p.dx * size.width, p.dy * size.height),
      ], true),
      Paint()
        ..color = Colors.deepOrange
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_Guide oldDelegate) => true;
}
