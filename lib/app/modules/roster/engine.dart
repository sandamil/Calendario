import 'dart:math' as math;

class Rotation {
  final List<String> codes;
  final List<int> exceptions;
  final int observations;
  Rotation(this.codes, this.exceptions, this.observations);
  double get agreement => 1 - exceptions.length / observations;
  String at(int index) => codes[index % codes.length];
  List<int> uncertain(List<String> observed) => [
    for (var i = 0; i < observed.length; i++)
      if (!specialDay(observed[i]) &&
          (observed[i] == '?' || observed[i] != at(i)))
        i,
  ];
}

/// Prefer repeated observations and a unique majority. Unknown cells
/// retain their index. A compact cycle wins over a multiple of that cycle.
Rotation? detectCycle(List<String> cells) => rotations(cells).firstOrNull;

bool specialDay(String c) => const {
  'V',
  'VAC',
  'VACACIONES',
  'BAJA',
  'IT',
  'FEST',
  'FESTIVO',
  'CAMBIO',
}.contains(c);

List<Rotation> rotations(List<String> cells) {
  if (cells.any((v) => v.contains('?') && v != '?')) return [];
  final count = cells.where((v) => v != '?').length;
  if (count < 4 || count < cells.length * .75) return [];
  final options = <Rotation>[];
  for (int p = 1; p <= math.min(183, cells.length ~/ 2); p++) {
    final codes = <String>[];
    for (var i = 0; i < p; i++) {
      final votes = <String, int>{};
      int total = 0;
      for (var j = i; j < cells.length; j += p) {
        final v = cells[j];
        if (v != '?') {
          votes[v] = (votes[v] ?? 0) + 1;
          total++;
        }
      }
      final winner = votes.entries
          .where((e) => e.value >= 2 && e.value * 2 > total)
          .firstOrNull;
      // One legible day plus an explicit hole can suggest a phase when
      // the rest of the two cycles match. Never treat a tie as a vote.
      if (winner == null &&
          total == 1 &&
          p >= 4 &&
          cells.length >= p * 2 &&
          cells.length - count <= p ~/ 4 &&
          count >= p * 2 - 1) {
        codes.add(votes.keys.single);
        continue;
      }
      if (winner == null) break;
      codes.add(winner.key);
    }
    if (codes.length != p) continue;
    final errors = [
      for (var i = 0; i < cells.length; i++)
        if (cells[i] != '?' && cells[i] != codes[i % p]) i,
    ];
    if (errors.length > count * .15 || (count < 2 * p && errors.isNotEmpty)) {
      continue;
    }
    if (options.any(
      (short) =>
          p % short.codes.length == 0 &&
          List.generate(p, short.at).join('\u0000') == codes.join('\u0000'),
    )) {
      continue;
    }
    options.add(Rotation(codes, errors, count));
    // A longer period cannot improve a perfect fit with full coverage.
    if (errors.isEmpty && count == cells.length) break;
  }
  options.sort((a, b) {
    final diff = a.exceptions.length.compareTo(b.exceptions.length);
    return diff != 0 ? diff : a.codes.length.compareTo(b.codes.length);
  });
  return options;
}

bool safeProjection(List<String> cells, Rotation? cycle) =>
    cycle != null &&
    !cells.contains('?') &&
    !cycle.codes.any(specialDay) &&
    cycle.exceptions.every((i) => specialDay(cells[i]));

class RosterRow {
  final String name;
  final List<String> cells;
  final int firstDay;
  final bool ambiguous;
  RosterRow(this.name, this.cells, this.firstDay, {this.ambiguous = false});
}

List<String> tokens(String text) => text
    .trim()
    .split(RegExp(r'[\s,;|]+'))
    .where((s) => s.isNotEmpty)
    .map((s) => s.toUpperCase())
    .toList();

DateTime? headingMonth(String input) {
  const names = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];
  final match = RegExp(r'\b([a-z]+|\d{1,2})[ /.-]+(?:de +)?(20\d\d)\b')
      .firstMatch(input.toLowerCase());
  if (match == null) return null;
  final m = int.tryParse(match[1]!) ?? names.indexOf(match[1]!) + 1;
  final y = int.parse(match[2]!);
  return m > 0 && m <= 12 && y <= 2050 ? DateTime(y, m) : null;
}

List<RosterRow> parseRows(String text) {
  final result = <RosterRow>[];
  int width = 0, first = 1, prefix = 0;
  for (final line in text.split('\n')) {
    if (line.trim().isEmpty) continue;
    final tabular =
        line.contains('\t') || line.contains(';') || line.contains(',');
    final parts = tabular
        ? line
              .replaceAll('\r', '')
              .split(
                line.contains('\t')
                    ? '\t'
                    : line.contains(';')
                    ? ';'
                    : ',',
              )
              .map((x) => x.trim().isEmpty ? '?' : x.trim().toUpperCase())
              .toList()
        : tokens(line);
    if (parts.isEmpty) continue;
    int run = 0, start = 0;
    for (int i = 0; i < parts.length; i++) {
      final n = int.tryParse(parts[i]);
      if (n == null || n < 1 || n > 31) continue;
      int k = 1;
      while (i + k < parts.length &&
          int.tryParse(parts[i + k]) == n + k &&
          n + k <= 31) {
        k++;
      }
      if (k > run) {
        run = k;
        start = n;
      }
      i += k - 1;
    }
    if (run >= 3 &&
        !(width > 0 && parts.length == width + prefix && start != first)) {
      prefix = parts.indexWhere((v) => int.tryParse(v) == start);
      final trailing = parts.skip(prefix + run);
      if (trailing.any((v) => int.tryParse(v) != null) ||
          parts.take(prefix).any((v) => int.tryParse(v) != null)) {
        throw const FormatException(
          'Hay un salto en la cabecera de días. Revisa las columnas o pega la secuencia con ? en los huecos.',
        );
      }
      width = run;
      first = start;
      continue;
    }
    if (headingMonth(line) != null && parts.length < 5) continue;
    if (width > 0 && parts.length >= 2) {
      if (parts.length == 2 &&
          parts.last.length == width &&
          RegExp(r'^[MTNLVBD]+$').hasMatch(parts.last)) {
        parts.replaceRange(1, 2, parts.last.split(''));
      }
      final split = parts.length - width;
      final structured = tabular;
      final uncertain =
          split < 0 ||
          (structured
              ? split != prefix
              : split < prefix ||
                    split > prefix + 1 ||
                    (split > prefix &&
                        (prefix == 0 ||
                            parts[split - 1].length <= 2 ||
                            specialDay(parts[split - 1]) ||
                            parts[split - 1].contains(':') ||
                            int.tryParse(parts.last) != null)));
      final leading = uncertain ? math.min(prefix, parts.length) : split;
      final cells = parts.skip(leading).toList();
      final name = leading == 0
          ? 'Fila ${result.length + 1}'
          : parts.take(leading).join(' ');
      result.add(RosterRow(name, cells, first, ambiguous: uncertain));
    } else if (parts.length >= 2 && parts.length <= 366) {
      result.add(RosterRow('Fila ${result.length + 1}', parts, 1));
    }
    if (result.length >= 250) break;
  }
  return result;
}

/// Position words relative to day headers before converting OCR to tabular text.
String alignWords(List<List<Object?>> words) {
  if (words.isEmpty) return '';
  final items = words
      .where((w) => w.length >= 4 && w[0].toString().trim().isNotEmpty)
      .toList();
  double n(List<Object?> a, int i) => (a[i] as num).toDouble();
  items.sort((a, b) => n(a, 2).compareTo(n(b, 2)));
  final lines = <List<List<Object?>>>[];
  for (final w in items) {
    if (lines.isEmpty ||
        (n(lines.last.first, 2) - n(w, 2)).abs() > math.max(2, n(w, 3) * .65)) {
      lines.add([]);
    }
    lines.last.add(w);
  }
  final out = <String>[];
  List<double> centers = [];
  int headerStart = 1;
  for (final row in lines) {
    row.sort((a, b) => n(a, 1).compareTo(n(b, 1)));
    final values = row.map((w) => w.first.toString().trim()).toList();
    final header = dayColumns(row);
    if (header != null) {
      centers = header.positions;
      headerStart = header.first;
      out.add(
        [
          'Equipo',
          for (int i = 0; i < centers.length; i++) header.first + i,
        ].join('\t'),
      );
      continue;
    }
    if (centers.isEmpty) {
      if (headingMonth(values.join(' ')) != null) out.add(values.join(' '));
      continue;
    }
    if (row.any(
      (word) =>
          n(word, 1) >
          centers.last +
              (centers.last - centers.first) / (centers.length - 1) * .55,
    )) {
      throw const FormatException(
        'Hay datos a la derecha del último día reconocido. Recorta solo las columnas de días o pega la secuencia completa.',
      );
    }
    final cells = List.filled(centers.length, '?');
    final names = <String>[];
    final gap = (centers.last - centers.first) / (centers.length - 1);
    if (headerStart > 1 &&
        row.any(
          (w) =>
              (n(w, 1) - centers.first + gap).abs() < gap * .34 &&
              w.first.toString().length <= 2,
        )) {
      throw const FormatException(
        'Puede faltar la primera fecha. Comprueba el inicio o usa la cuadrícula manual.',
      );
    }
    final used = <int>{};
    for (final w in row) {
      final x = n(w, 1);
      if (x < centers.first - gap * .55) {
        names.add(w.first.toString());
        continue;
      }
      final i = centers.indexed
          .reduce((a, b) => (a.$2 - x).abs() < (b.$2 - x).abs() ? a : b)
          .$1;
      if ((centers[i] - x).abs() > gap * .42) continue;
      final code = w.first.toString().trim().toUpperCase();
      if (used.add(i)) {
        cells[i] = code;
      } else if (cells[i] != code) {
        cells[i] = '?';
      }
    }
    out.add(
      [
        names.isEmpty ? 'Fila ${out.length}' : names.join(' '),
        ...cells,
      ].join('\t'),
    );
  }
  if (centers.isEmpty) {
    throw const FormatException(
      'No se pudo verificar la cabecera. Usa la cuadrícula manual o indica los días en el texto.',
    );
  }
  return out.join('\n');
}

/// Estimate the spacing from the two ends and verify all interior anchors.
/// A missing number is recoverable only when geometry supports that exact gap.
({int first, List<double> positions})? dayColumns(List<List<Object?>> row) {
  final numbered = <(int, double)>[];
  for (final w in row) {
    final match = RegExp(
      r'^(?:[LMXJVSD]\s*)?(\d{1,2})(?:\s*[LMXJVSD])?$',
      caseSensitive: false,
    ).firstMatch(w.first.toString().trim());
    if (match == null) continue;
    final day = int.parse(match[1]!);
    if (day > 0 && day <= 31) numbered.add((day, (w[1] as num).toDouble()));
  }
  if (numbered.length < 3) return null;
  final (start, left) = numbered.first;
  final (end, right) = numbered.last;
  final span = end - start + 1;
  if (span < 3 || right <= left || numbered.length < span * .72) return null;
  final step = (right - left) / (span - 1);
  final anchors = <int, double>{};
  for (final (day, x) in numbered) {
    if (day < start || day > end) continue;
    if ((left + (day - start) * step - x).abs() <= step * .33) anchors[day] = x;
  }
  if (anchors.length < (span < 6 ? span : span * .75)) return null;
  return (
    first: start,
    positions: List.generate(
      span,
      (i) => anchors[start + i] ?? left + i * step,
    ),
  );
}

/// Correct only the suffix starting at the selected day. Never discard a
/// nonempty last cell when inserting a missing day.
List<String> correctOffset(List<String> codes, int i, {required bool insert}) {
  final next = [...codes];
  if (insert) {
    next.insert(i, '?');
  } else {
    next.removeAt(i);
  }
  return next;
}
