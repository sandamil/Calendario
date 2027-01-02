import 'dart:io';

import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/home/providers/calendar_window.dart';

import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  test(
    'SQLite conserva notas a las 00:00 en invierno, verano y cambios horarios',
    () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await Directory.systemTemp.createTemp('medianoche');
      final db = NotasDB.forTesting(
        factory: databaseFactoryFfi,
        path: '${dir.path}/n.db',
      );
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
      final dates = [
        DateTime(2027, 1, 1),
        DateTime(2027, 3, 28),
        DateTime(2027, 7, 1),
        DateTime(2027, 10, 31),
      ];
      for (final d in dates) {
        await db.insertNotas(
          Task(
            title: d.toString(),
            startTimeMilliseconds: d.millisecondsSinceEpoch,
            endTimeMilliseconds: d.millisecondsSinceEpoch,
          ),
        );
      }
      final index = NoteIndex(await db.getNotesFromDB());
      for (final d in dates) {
        expect(index.byDay[d]!.single.title, d.toString());
      }
    },
  );

  test(
    'Deshacer conserva cambios posteriores y revierte el lote completo',
    () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await Directory.systemTemp.createTemp('brush');
      final db = CalendarioDB.forTesting(
        factory: databaseFactoryFfi,
        path: '${dir.path}/s.db',
      );
      addTearDown(() async {
        await db.closeDb();
        await dir.delete(recursive: true);
      });
      final items = [
        for (var i = 1; i <= 2; i++)
          CuadranteDay(
            dateTime: DateTime(2027, 5, i),
            title: 'N',
            cuadranteName: 'Test',
            startHour: '22:00',
            endHour: '06:00',
            color: '#ffffff',
            description: '',
          ),
      ];
      final ids = await db.addCuadranteItems(items);
      final fresh = CuadranteDay.fromMap(items.first.toMap())
        ..syncKey = null
        ..dateTime = DateTime(2027, 6, 1);
      await expectLater(
        db.addCuadranteItems([
          fresh,
          CuadranteDay.fromMap(items.last.toMap())..syncKey = null,
        ], requireEmptyDays: true),
        throwsStateError,
      );
      expect(await db.getCuadranteList(), hasLength(2));
      await db.undoAddedItems(items, ids);
      expect(await db.getCuadranteList(), isEmpty);
      final next = await db.addCuadranteItems(items);
      final changed = (await db.fetchItem(next.last))!..title = 'M';
      await db.updateItem(changed);
      await expectLater(db.undoAddedItems(items, next), throwsStateError);
      expect(await db.getCuadranteList(), hasLength(2));
    },
  );
}
