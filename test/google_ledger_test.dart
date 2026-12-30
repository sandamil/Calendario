import 'dart:io';

import 'package:calendario2/app/modules/migration/ledger.dart';
import 'package:calendario2/app/modules/migration/calendar_file.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/model/turno_type.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory dir;
  late NotasDB notes;
  late CalendarioDB shifts;
  late Ledger ledger;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('google-migration');
    notes = NotasDB.forTesting(
      factory: databaseFactoryFfi,
      path: '${dir.path}/n.db',
    );
    shifts = CalendarioDB.forTesting(
      factory: databaseFactoryFfi,
      path: '${dir.path}/s.db',
    );
    ledger = Ledger(await notes.db, false);
  });
  tearDown(() async {
    await notes.close();
    await shifts.closeDb();
    await dir.delete(recursive: true);
  });
  Appointment event(int i, [String title = 'M']) => Appointment(
    'Work',
    '$i',
    title,
    DateTime(2027, 1, i, 8),
    DateTime(2027, 1, i, 16),
    minutes: 10,
  );
  test('rollback completo y edición protegida', () async {
    final db = ledger.db;
    final list = await ledger.preview([event(1), event(2)], 'Work');
    await db.execute(
      "CREATE TRIGGER fail_second BEFORE INSERT ON Notas WHEN (SELECT count(*) FROM Notas)>0 BEGIN SELECT RAISE(ABORT,'test'); END",
    );
    await expectLater(ledger.apply(list), throwsA(anything));
    expect(await db.query('Notas'), isEmpty);
    expect(await ledger.history(), isEmpty);
    await db.execute('DROP TRIGGER fail_second');
    expect(await ledger.apply(list), 2);
    expect(
      (await ledger.preview([event(1)], 'Work')).single.state,
      Decision.same,
    );
    final changed = await ledger.preview([event(1, 'T')], 'Work');
    expect(changed.single.state, Decision.update);
    changed.single.selected = true;
    await ledger.apply(changed);
    await ledger.undo((await ledger.history()).first['batch']);
    expect((await db.query('Notas')).first['title'], 'M');
    await db.update('Notas', {'title': 'Protegida'}, where: 'id=1');
    expect(
      (await ledger.preview([event(1)], 'Work')).single.state,
      Decision.local,
    );
    await expectLater(
      ledger.undo((await ledger.history()).first['batch']),
      throwsFormatException,
    );
    expect((await db.query('Notas')).length, 2);
  });
  test('turno y reversión', () async {
    final l = Ledger((await shifts.database)!, true);
    final t = TurnoType(
      title: 'Mañana',
      startHour: '08:00',
      endHour: '16:00',
      color: '#006688',
    );
    expect(await l.apply(await l.preview([event(1)], 'Grupo', type: t)), 1);
    expect((await shifts.getCuadranteList()).single.title, 'Mañana');
    expect(await l.undo((await l.history()).single['batch']), 1);
    expect(await shifts.getCuadranteList(), isEmpty);
  });
  test('1000 citas no duplicadas', () async {
    final events = List.generate(1000, (i) => event(i + 1));
    expect(await ledger.apply(await ledger.preview(events, 'Casa')), 1000);
    expect(
      (await ledger.preview(
        events,
        'Casa',
      )).every((e) => e.state == Decision.same),
      true,
    );
  });
  test(
    'si el destino cambia tras la vista previa se interrumpe el lote',
    () async {
      await ledger.apply(await ledger.preview([event(1)], 'Casa'));
      final update = await ledger.preview([
        event(2),
        event(1, 'Cambio'),
      ], 'Casa');
      update.last.selected = true;
      await ledger.db.update('Notas', {'title': 'Edición posterior'});
      await expectLater(ledger.apply(update), throwsFormatException);
      expect(
        (await ledger.db.query('Notas')).single['title'],
        'Edición posterior',
      );
    },
  );
  test('al reconocer un envío se evita repetirlo', () async {
    await ledger.apply(await ledger.preview([event(1)], 'Casa'));
    await ledger.db.update('Notas', {'title': 'Editada'});
    final local = (await ledger.preview([event(1)], 'Casa')).single;
    expect(local.state, Decision.local);
    await ledger.published(local);
    expect(
      (await ledger.preview([event(1, 'Editada')], 'Casa')).single.state,
      Decision.same,
    );
  });
  test('un turno de noche protege el descanso ante un solapamiento', () async {
    final l = Ledger((await shifts.database)!, true);
    final night = TurnoType(
      title: 'Noche',
      startHour: '22:00',
      endHour: '08:00',
    );
    final morning = TurnoType(
      title: 'Mañana',
      startHour: '07:00',
      endHour: '15:00',
    );
    await l.apply(await l.preview([event(1)], 'Equipo', type: night));
    expect(
      (await l.preview([event(2)], 'Equipo', type: morning)).single.state,
      Decision.conflict,
    );
  });
}
