import 'reader_panel.dart';
import '../../../config/theme/calendar_surfaces.dart';

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

typedef Layout = Map<String, int>;

// Score long dark rules along candidate slopes on a bounded preview.
double slopeOf(img.Image a) {
  final step = math.max(1, a.width ~/ 600);
  final dark = [
    for (int x = 0; x < a.width; x += step)
      [
        for (int y = 0; y < a.height; y++)
          if (a.getPixel(x, y).luminance < 115) y,
      ],
  ];
  int best = 0;
  double high = 0, flat = 0;
  for (var k = -20; k <= 20; k++) {
    final hist = List.filled(a.height + a.width ~/ 5 + 4, 0);
    for (int x = 0; x < a.width; x += step) {
      final shift = ((a.width / 2 - x) * k * .0035).round() + a.width ~/ 10;
      for (final y in dark[x ~/ step]) {
        hist[y + shift]++;
      }
    }
    final score = hist.fold<double>(0, (sum, n) => sum + n * n * n.toDouble());
    if (k == 0) flat = score;
    if (score > high) {
      high = score;
      best = k;
    }
  }
  return high > flat * 1.25 ? best * .0035 : 0;
}

List<int> rules(img.Image a, bool vertical) {
  final n = vertical ? a.width : a.height, span = vertical ? a.height : a.width;
  final found = <int>[];
  int? start;
  for (int i = 0; i <= n; i++) {
    int count = 0;
    if (i < n) {
      for (int j = 0; j < span; j++) {
        if (a.getPixel(vertical ? i : j, vertical ? j : i).luminance < 150) {
          count++;
        }
      }
    }
    if (count > span * .52) {
      start ??= i;
    } else if (start != null) {
      if (i - start <= math.max(6, n * .02)) found.add((start + i - 1) ~/ 2);
      start = null;
    }
  }
  return found;
}

(Uint8List, Layout) prepareGrid(Uint8List bytes) {
  var a = img.decodeJpg(bytes)!;
  final preview = math.max(a.width, a.height) > 760
      ? (a.width > a.height
            ? img.copyResize(a, width: 760)
            : img.copyResize(a, height: 760))
      : a;
  final slope = slopeOf(preview);
  if (slope != 0) {
    final pad = (a.width * slope.abs() / 2).ceil();
    final b = img.Image(width: a.width, height: a.height + 2 * pad);
    img.fill(b, color: img.ColorRgb8(255, 255, 255));
    for (int x = 0; x < a.width; x++) {
      final dy = pad + ((a.width / 2 - x) * slope).round();
      for (int y = 0; y < a.height; y++) {
        b.setPixel(x, y + dy, a.getPixel(x, y));
      }
    }
    a = b;
    bytes = img.encodeJpg(a, quality: 95);
  }
  final xs = rules(a, true), ys = rules(a, false);
  if (xs.length >= 4 &&
      xs[1] - xs[0] > (xs.last - xs[1]) / (xs.length - 2) * 1.6) {
    xs.removeAt(0);
  }
  final grid = xs.length >= 4 && xs.length <= 32 && ys.length >= 2;
  return (
    bytes,
    {
      'left': grid ? (xs.first * 1000 / a.width).round() : 0,
      'right': grid ? (xs.last * 1000 / a.width).round() : 1000,
      'top': grid ? (ys.first * 1000 / a.height).round() : 0,
      'bottom': grid ? (ys.last * 1000 / a.height).round() : 1000,
      'days': grid ? xs.length - 1 : 30,
      'rows': grid ? (ys.length - 1).clamp(1, 100) : 1,
      'row': grid && ys.length > 2 ? 1 : 0,
      'first': 1,
    },
  );
}

// Keep original colours for the key. Correct local lighting only on the OCR copy.
Uint8List enhance(Uint8List bytes) {
  final a = img.decodeJpg(bytes)!;
  final block = math.max(48, a.width ~/ 18);
  for (int y = 0; y < a.height; y += block) {
    for (int x = 0; x < a.width; x += block) {
      final endX = math.min(x + block, a.width),
          endY = math.min(y + block, a.height);
      final levels = <int>[];
      for (int j = y; j < endY; j += 3) {
        for (int i = x; i < endX; i += 3) {
          levels.add(a.getPixel(i, j).luminance.round());
        }
      }
      levels.sort();
      final invert = levels[levels.length ~/ 2] < 100;
      final bg = invert
          ? 255 - levels[levels.length ~/ 10]
          : levels[levels.length * 9 ~/ 10];
      for (int j = y; j < endY; j++) {
        for (int i = x; i < endX; i++) {
          final p = a.getPixel(i, j);
          final v = invert ? 255 - p.luminance : p.luminance;
          final tone = (255 - (bg - v) * 1.45).round().clamp(0, 255);
          p.setRgb(tone, tone, tone);
        }
      }
    }
  }
  return img.encodeJpg(a, quality: 96);
}

(Uint8List, List<String>) extractRow((Uint8List, Layout) data) {
  final (bytes, g) = data;
  final a = img.decodeJpg(bytes)!;
  final n = g['days']!, x = a.width * g['left']! / 1000;
  final w = a.width * (g['right']! - g['left']!) / 1000 / n;
  final h = a.height * (g['bottom']! - g['top']!) / 1000 / g['rows']!;
  final y = a.height * g['top']! / 1000 + h * g['row']!;
  if (w < 6 || h < 6) {
    throw const FormatException('Amplía la fila o ajusta la cuadrícula.');
  }
  final colors = <String>[];
  final out = img.Image(width: n * 96, height: 96);
  img.fill(out, color: img.ColorRgb8(255, 255, 255));
  for (int i = 0; i < n; i++) {
    var tile = img.copyCrop(
      a,
      x: (x + w * (i + .06)).floor(),
      y: (y + .06 * h).floor(),
      width: (w * .88).floor(),
      height: (h * .88).floor(),
    );
    final rgb = [<int>[], <int>[], <int>[]];
    for (final p in img.copyResize(tile, width: 12, height: 12)) {
      for (int c = 0; c < 3; c++) {
        rgb[c].add(p[c].toInt());
      }
    }
    final values = [for (final samples in rgb) (samples..sort())[72]];
    colors.add(
      values.reduce(math.max) - values.reduce(math.min) < 28
          ? '?'
          : '#${values.map((v) => (v ~/ 32 * 32 + 16).toRadixString(16).padLeft(2, '0')).join().toUpperCase()}',
    );
    final bg = (values[0] * .299 + values[1] * .587 + values[2] * .114);
    if (bg < 110) tile = img.invert(tile);
    final threshold = (bg < 110 ? 255 - bg : bg) - 60;
    int x0 = tile.width, y0 = tile.height, x1 = -1, y1 = -1;
    for (final p in tile) {
      if (p.luminance > threshold) continue;
      x0 = math.min(p.x, x0);
      x1 = math.max(p.x, x1);
      y0 = math.min(p.y, y0);
      y1 = math.max(p.y, y1);
    }
    if (x1 < x0 || y1 < y0) continue;
    tile = img.copyCrop(
      tile,
      x: x0,
      y: y0,
      width: x1 - x0 + 1,
      height: y1 - y0 + 1,
    );
    final scale = math.min(76 / tile.width, 48 / tile.height);
    final t = img.copyResize(
      tile,
      width: math.max(1, (tile.width * scale).round()),
      height: math.max(1, (tile.height * scale).round()),
      interpolation: img.Interpolation.linear,
    );
    img.compositeImage(
      out,
      t,
      dstX: i * 96 + (96 - t.width) ~/ 2,
      dstY: (96 - t.height) ~/ 2,
    );
  }
  return (img.encodeJpg(out, quality: 96), colors);
}

List<String> readTiles(List words, int count) {
  final groups = List.generate(count, (_) => <List>[]);
  for (final w in words.whereType<List>()) {
    if (w.length < 4) continue;
    final i = (w[1] / 96).floor() as int;
    if (i >= 0 && i < count) groups[i].add(w);
  }
  return [
    for (final group in groups)
      group.isEmpty
          ? '?'
          : (group..sort((a, b) => (a[1] as num).compareTo(b[1])))
                .map((w) => w.first.toString().toUpperCase())
                .join(),
  ];
}

class GridReview extends StatefulWidget {
  const GridReview(this.bytes, this.initial, {super.key});
  final Uint8List bytes;
  final Layout initial;
  @override
  State<GridReview> createState() => _GridReviewState();
}

class _GridReviewState extends State<GridReview> {
  late final g = {...widget.initial};
  @override
  Widget build(BuildContext context) {
    final rows = g['rows']!, row = g['row']!;
    Widget number(String title, String key, int max) => Row(
      children: [
        Expanded(child: Text('$title · ${g[key]! + (key == 'row' ? 1 : 0)}')),
        for (final d in [-1, 1])
          IconButton(
            icon: Icon(d < 0 ? Icons.remove : Icons.add),
            onPressed: () => setState(() {
              g[key] = (g[key]! + d).clamp(key == 'row' ? 0 : 1, max);
              g['row'] = math.min(g['rows']! - 1, g['row']!);
              g['first'] = math.min(g['first']!, 32 - g['days']!);
            }),
          ),
      ],
    );
    Widget bounds(String a, String b) => RangeSlider(
      min: 0,
      max: 1000,
      values: RangeValues(g[a]!.toDouble(), g[b]!.toDouble()),
      onChanged: (v) {
        if (v.end - v.start >= 15) {
          setState(() {
            g[a] = v.start.round();
            g[b] = v.end.round();
          });
        }
      },
    );
    return Scaffold(
      backgroundColor: CalendarSurfaces.background(
        Theme.of(context).brightness == Brightness.dark,
      ),
      appBar: readerBar(context, 'Revisar tabla'),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            const Text(
              'Ajusta los límites al bloque de días, sin nombres. Cuenta también la cabecera si está dentro. Toca tu fila para seleccionarla.',
            ),
            InteractiveViewer(
              maxScale: 8,
              child: LayoutBuilder(
                builder: (_, box) {
                  final info = img.JpegDecoder().startDecode(widget.bytes)!;
                  final h = box.maxWidth * info.height / info.width;
                  return GestureDetector(
                    onTapUp: (e) => setState(() {
                      g['row'] =
                          ((e.localPosition.dy * 1000 / h - g['top']!) *
                                  rows /
                                  (g['bottom']! - g['top']!))
                              .floor()
                              .clamp(0, rows - 1);
                    }),
                    child: CustomPaint(
                      foregroundPainter: _Grid({...g}),
                      child: Image.memory(
                        widget.bytes,
                        width: box.maxWidth,
                        height: h,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            ReaderPanel('Días y filas', [
              number('Columnas de días', 'days', 31),
              number('Primer día', 'first', 32 - g['days']!),
              number('Filas', 'rows', 100),
              number('Fila elegida', 'row', rows - 1),
            ]),
            ReaderPanel('Ajustar límites', [
              const Text('Límites izquierdo y derecho'),
              bounds('left', 'right'),
              const Text('Límites superior e inferior'),
              bounds('top', 'bottom'),
            ]),
            for (final color in [false, true])
              FilledButton.tonal(
                onPressed: () => Navigator.pop(context, (g, color)),
                child: Text(
                  color
                      ? 'Leer colores de esta fila'
                      : 'Leer códigos de esta fila',
                ),
              ),
            Text(
              'Fila ${row + 1} de $rows · comprueba el primer y último día.',
            ),
          ],
        ),
      ),
    );
  }
}

class _Grid extends CustomPainter {
  _Grid(this.g);
  final Layout g;
  @override
  void paint(Canvas canvas, Size s) {
    final x = s.width * g['left']! / 1000, y = s.height * g['top']! / 1000;
    final w = s.width * (g['right']! - g['left']!) / 1000 / g['days']!,
        h = s.height * (g['bottom']! - g['top']!) / 1000 / g['rows']!;
    canvas.drawRect(
      Rect.fromLTWH(x, y + h * g['row']!, w * g['days']!, h),
      Paint()..color = const Color(0x5500BFA5),
    );
    final p = Paint()
      ..color = Colors.deepOrange
      ..style = PaintingStyle.stroke;
    for (int i = 0; i <= g['days']!; i++) {
      canvas.drawLine(
        Offset(x + w * i, y),
        Offset(x + w * i, y + h * g['rows']!),
        p,
      );
    }
    for (int i = 0; i <= g['rows']!; i++) {
      canvas.drawLine(
        Offset(x, y + h * i),
        Offset(x + w * g['days']!, y + h * i),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_Grid old) => true;
}
