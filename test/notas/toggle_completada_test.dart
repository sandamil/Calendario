import 'dart:io';

import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/notas/providers/notas_list_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory directory;
  late NotasDB db;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('toggle-nota-');
    db = NotasDB.forTesting(
      factory: databaseFactoryFfi,
      path: '${directory.path}/notes.db',
    );
  });

  tearDown(() async {
    await db.close();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  Task nuevaNota() => Task(
    title: 'Comprar pan',
    notes: 'En la panadería',
    startTimeMilliseconds: DateTime(2026, 12, 22, 10).millisecondsSinceEpoch,
    endTimeMilliseconds: DateTime(2026, 12, 22, 11).millisecondsSinceEpoch,
    recurrence: 'weekly',
  );

  test('toggle marca completada y lo persiste en BD', () async {
    final id = await db.insertNotas(nuevaNota());
    expect(id, greaterThan(0));

    final stored = await db.select(id);
    final completada = await toggleNotaCompletadaEnBD(db, stored);

    expect(completada.isCompleted, isTrue);
    final reread = await db.select(id);
    expect(reread.isCompleted, isTrue);

    // Persiste al cerrar y reabrir la base de datos (como al reiniciar).
    await db.close();
    final reopened = await db.select(id);
    expect(reopened.isCompleted, isTrue);
    // select() no debe perder la recurrencia (regresión).
    expect(reread.recurrence, 'weekly');
  });

  test('toggle dos veces vuelve a pendiente', () async {
    final id = await db.insertNotas(nuevaNota()..isCompleted = true);

    final stored = await db.select(id);
    expect(stored.isCompleted, isTrue);

    final pendiente = await toggleNotaCompletadaEnBD(db, stored);
    expect(pendiente.isCompleted, isFalse);
    expect((await db.select(id)).isCompleted, isFalse);
  });

  test('toggle funciona aunque la nota recibida esté desactualizada', () async {
    final id = await db.insertNotas(nuevaNota());
    // Objeto "copia" como el de una ocurrencia: completada=false pero con
    // fechas desplazadas. Debe gobernar el estado guardado en BD.
    final copia = nuevaNota()
      ..id = id
      ..startTimeMilliseconds = DateTime(
        2026,
        12,
        29,
        10,
      ).millisecondsSinceEpoch;

    final result = await toggleNotaCompletadaEnBD(db, copia);
    expect(result.isCompleted, isTrue);
    expect((await db.select(id)).isCompleted, isTrue);
  });
}
