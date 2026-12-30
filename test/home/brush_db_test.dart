import 'dart:io';

import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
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
