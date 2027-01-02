import 'package:calendario2/app/components/calendar_menu.dart';

import 'reader_panel.dart';

import 'package:calendario2/app/components/calendar_page.dart';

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
  const CropRoster(this.bytes, {super.key, this.previous});
  final (List<Offset>, int, bool)? previous;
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
  final zoom = TransformationController();
  int? dragging;
  int selected = 0;
  static const names = [
    'Superior izquierda',
    'Superior derecha',
    'Inferior derecha',
    'Inferior izquierda',
  ];
  @override
  void initState() {
    super.initState();
    final previous = widget.previous;
    if (previous != null) {
      points.setAll(0, previous.$1);
      turns = previous.$2;
      contrast = previous.$3;
    }
  }

  void nudge(int dx, int dy) {
    final p = points[selected];
    final width = turns.isEven ? size.width : size.height;
    final height = turns.isEven ? size.height : size.width;
    setState(
      () => points[selected] = Offset(
        (p.dx + dx / width).clamp(0, 1),
        (p.dy + dy / height).clamp(0, 1),
      ),
    );
  }

  @override
  void dispose() {
    zoom.dispose();
    super.dispose();
  }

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
    return CalendarPage(
      child: Scaffold(
        backgroundColor: CalendarSurfaces.background(
          Theme.of(context).brightness == Brightness.dark,
        ),
        appBar: readerBar(
          context,
          'Ajustar foto',
          actions: [
            IconButton(
              tooltip: 'Restablecer zoom',
              icon: const Icon(Icons.zoom_out_map),
              onPressed: () => zoom.value = Matrix4.identity(),
            ),
            IconButton(
              tooltip: 'Girar',
              onPressed: () => setState(() {
                zoom.value = Matrix4.identity();
                turns = (turns + 1) % 4;
                points.setAll(0, corners);
                selected = 0;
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
                  'Incluye fechas y nombres. Arrastra las esquinas o toca una y usa las flechas.',
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (_, box) {
                    // Keep the entire touch target inside the hit-test bounds.
                    const radius = 26.0;
                    final available = Size(
                      box.maxWidth - 2 * radius,
                      box.maxHeight - 2 * radius,
                    );
                    if (available.isEmpty) return const SizedBox.shrink();
                    final aspect = turns.isEven ? ratio : 1 / ratio;
                    final w = math.min(
                      available.width,
                      available.height * aspect,
                    );
                    final h = w / aspect;
                    final photo = Rect.fromCenter(
                      center: box.biggest.center(Offset.zero),
                      width: w,
                      height: h,
                    );
                    final active = dragging == null ? null : points[dragging!];
                    return InteractiveViewer(
                      transformationController: zoom,
                      maxScale: 6,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned.fromRect(
                            rect: photo,
                            child: RotatedBox(
                              quarterTurns: turns,
                              child: Image.memory(
                                widget.bytes,
                                fit: BoxFit.fill,
                              ),
                            ),
                          ),
                          Positioned.fromRect(
                            rect: photo,
                            child: CustomPaint(painter: _Guide([...points])),
                          ),
                          for (var i = 0; i < 4; i++)
                            Positioned(
                              left: photo.left + points[i].dx * w - radius,
                              top: photo.top + points[i].dy * h - radius,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(() => selected = i),
                                onScaleStart: (_) => setState(() {
                                  selected = i;
                                  dragging = i;
                                }),
                                onScaleEnd: (_) =>
                                    setState(() => dragging = null),
                                onScaleUpdate: (e) => setState(() {
                                  points[i] = Offset(
                                    (points[i].dx + e.focalPointDelta.dx / w)
                                        .clamp(0, 1),
                                    (points[i].dy + e.focalPointDelta.dy / h)
                                        .clamp(0, 1),
                                  );
                                }),
                                child: SizedBox.square(
                                  dimension: radius * 2,
                                  child: Icon(
                                    Icons.adjust,
                                    semanticLabel: names[i],
                                    color: selected == i
                                        ? Colors.blue
                                        : Colors.deepOrange,
                                    size: selected == i ? 36 : 30,
                                    shadows: const [
                                      Shadow(
                                        color: Colors.white,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          if (active != null)
                            Positioned(
                              left: (photo.left + w * active.dx - 44).clamp(
                                0,
                                math.max(0.0, box.maxWidth - 88),
                              ),
                              top:
                                  (photo.top +
                                          h * active.dy +
                                          (photo.top + h * active.dy > 116
                                              ? -110
                                              : 32))
                                      .clamp(
                                        0,
                                        math.max(0.0, box.maxHeight - 88),
                                      ),
                              child: IgnorePointer(
                                child: ClipOval(
                                  child: SizedBox.square(
                                    dimension: 88,
                                    child: Stack(
                                      children: [
                                        const Positioned.fill(
                                          child: ColoredBox(
                                            color: Colors.white,
                                          ),
                                        ),
                                        Positioned(
                                          left: 44 - w * active.dx * 2.5,
                                          top: 44 - h * active.dy * 2.5,
                                          width: w * 2.5,
                                          height: h * 2.5,
                                          child: RotatedBox(
                                            quarterTurns: turns,
                                            child: Image.memory(
                                              widget.bytes,
                                              fit: BoxFit.fill,
                                            ),
                                          ),
                                        ),
                                        const Center(
                                          child: Icon(
                                            Icons.add,
                                            color: Colors.deepOrange,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PopupMenuButton<int>(
                    tooltip: 'Elegir esquina. ${names[selected]}',
                    icon: Icon(
                      [
                        Icons.north_west,
                        Icons.north_east,
                        Icons.south_east,
                        Icons.south_west,
                      ][selected],
                    ),
                    initialValue: selected,
                    onSelected: (i) => setState(() => selected = i),
                    itemBuilder: (_) => [
                      for (int i = 0; i < 4; i++)
                        calendarOption(
                          i,
                          names[i],
                          [
                            Icons.north_west,
                            Icons.north_east,
                            Icons.south_east,
                            Icons.south_west,
                          ][i],
                        ),
                    ],
                  ),
                  for (final arrow in [
                    (Icons.arrow_back, 'izquierda', -1, 0),
                    (Icons.arrow_upward, 'arriba', 0, -1),
                    (Icons.arrow_downward, 'abajo', 0, 1),
                    (Icons.arrow_forward, 'derecha', 1, 0),
                  ])
                    IconButton(
                      tooltip: 'Mover ${arrow.$2} un píxel',
                      onPressed: () => nudge(arrow.$3, arrow.$4),
                      icon: Icon(arrow.$1),
                    ),
                ],
              ),
              if (!valid)
                Text(
                  'Separa las esquinas para poder leer la tabla.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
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
  bool shouldRepaint(_Guide oldDelegate) =>
      !listEquals(points, oldDelegate.points);
}
