import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:calendario2/app/modules/roster/engine.dart';
import 'package:calendario2/app/modules/roster/photo.dart';
import 'package:calendario2/app/modules/planner/planner.dart' show sheetText;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;

void main() {
  test('Conserva las columnas si el lector pierde el número de un día', () {
    final text = alignWords([
      for (int i = 1; i <= 10; i++)
        if (i != 4) ['$i', i * 50, 10, 20],
      ['Ana', 0, 50, 20],
      ['M', 50, 50, 20],
      ['N', 200, 50, 20],
      ['N', 201, 50, 20],
      ['L', 500, 50, 20],
    ]);
    final row = parseRows(text).single;
    expect(row.ambiguous, isFalse);
    expect(row.cells.join(), 'M??N?????L');
  });
  test('No recorta la última columna si falta su cabecera', () {
    expect(
      () => alignWords([
        for (int i = 1; i <= 7; i++) ['$i', i * 50, 10, 20],
        ['N', 400, 50, 20],
      ]),
      throwsFormatException,
    );
  });
  test('Una única laguna permite sugerir sin escribir una corrección', () {
    final values = tokens('M T N L M ? N L');
    final cycle = detectCycle(values)!;
    expect(cycle.codes.join(), 'MTNL');
    expect(cycle.uncertain(values), [5]);
    expect(values[5], '?');
    expect(detectCycle(tokens('M T N L M V N L')), isNull);
  });
  test('Corrección desde una fecha sin perder el extremo', () {
    final days = tokens('M T L N');
    final inserted = correctOffset(days, 2, insert: true);
    expect(inserted.join(), 'MT?LN');
    expect(correctOffset(inserted, 2, insert: false), days);
    expect(days.length, 4);
  });

  test('Distingue huecos explícitos de filas desplazadas', () {
    expect(
      parseRows('Equipo\t1\t2\t3\t4\nAna\tM\tT\tL').single.ambiguous,
      isTrue,
    );
    final safe = parseRows('Equipo\t1\t2\t3\t4\nAna\tM\t\tT\tL').single;
    expect(safe.ambiguous, isFalse);
    expect(safe.cells, ['M', '?', 'T', 'L']);
    expect(
      () => parseRows('Equipo 1 2 3 5 6\nAna M T L M T'),
      throwsFormatException,
    );
  });
  test('Ciclo de diez días iniciado en mitad del patrón', () {
    final input = 'TTNNLLLLMM'.split('');
    final r = detectCycle([...input, ...input])!;
    expect(r.codes, input);
    expect(r.at(24), 'L');
    expect(r.agreement, 1);
  });
  test('Excepciones y huecos conservan su posición', () {
    final data = 'MMTTNNLLLLMMTVNNLLLLMMTTNNLLLL'.split('');
    final r = detectCycle(data)!;
    expect(r.exceptions, [13]);
    expect(r.at(13), 'T');
    expect(data[13], 'V');
    data[13] = '?';
    expect(detectCycle(data)!.codes.length, 10);
    expect(detectCycle(tokens('M T N L')), isNull);
    expect(detectCycle(tokens('M T M L')), isNull);
    expect(detectCycle(tokens('? ? N ? ? N')), isNull);
  });
  test('Mes y trabajador sin incorporar otros nombres', () {
    const text =
        'Marzo de 2027\nEquipo 1 2 3 4 5 6\nAna Gil M T N L M M\nJuan MMNTLL';
    expect(headingMonth(text), DateTime(2027, 3));
    final rows = parseRows(text);
    expect(rows.first.name, 'ANA GIL');
    expect(rows.first.cells.join(), 'MTNLMM');
    expect(rows.last.cells.join(), 'MMNTLL');
  });
  test('Coordenadas OCR con cabecera mal leída y día vacío', () {
    final text = alignWords([
      for (int i = 1; i <= 12; i++) [i == 10 ? '100' : '$i', i * 100, 10, 20],
      ['José', 10, 50, 20],
      ['M', 100, 50, 20],
      ['T', 300, 50, 20],
      ['N', 1200, 50, 20],
    ]);
    final row = parseRows(text).single;
    expect(row.cells.take(3), ['M', '?', 'T']);
    expect(row.cells.length, 12);
    expect(row.cells.last, 'N');
  });
  test('Excel conserva celdas que faltan y cadenas compartidas', () {
    final a = Archive();
    void add(String file, String text) {
      final b = utf8.encode(text);
      a.addFile(ArchiveFile(file, b.length, b));
    }

    add('xl/sharedStrings.xml', '<sst><si><t>Ana</t></si></sst>');
    add(
      'xl/worksheets/sheet1.xml',
      '<worksheet><row><c r="B1"><v>1</v></c><c r="C1"><v>2</v></c><c r="D1"><v>3</v></c></row><row><c r="A2" t="s"><v>0</v></c><c r="B2"><v>M</v></c><c r="D2"><v>T</v></c></row></worksheet>',
    );
    final row = parseRows(
      sheetText(Uint8List.fromList(ZipEncoder().encode(a)), table: true),
    ).single;
    expect(row.name, 'ANA');
    expect(row.cells, ['M', '?', 'T']);
  });
  test('Foto girada, rectificada y limitada', () {
    final b = normalisePhoto(img.encodePng(img.Image(width: 80, height: 50)));
    final out = rectifyPhoto((
      b,
      [
        Offset.zero,
        const Offset(1, 0),
        const Offset(1, 1),
        const Offset(.1, .9),
      ],
      1,
      true,
    ));
    expect(img.decodeJpg(out)!.width, 50);
    expect(() => normalisePhoto(Uint8List(20)), throwsFormatException);
  });
  test('Reconoce rotaciones de hasta 62 días en una muestra anual', () {
    final sw = Stopwatch()..start();
    for (final p in [7, 10, 14, 21, 28, 62]) {
      final values = List.generate(366, (i) => 'C${i % p}');
      expect(detectCycle(values)!.codes.length, p);
    }
    debugPrint('Seis series anuales · ${sw.elapsedMicroseconds} µs');
  });
}
