import 'package:calendario2/app/data/local/calendar_database.dart';
import 'package:calendario2/app/data/local/note_actions.dart';
import 'package:calendario2/app/data/local/task_database.dart';
import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Agenda local en SQLite temporal, sin usar datos de la instalación',
    (tester) async {
      final factory = databaseFactory;
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final root = await factory.getDatabasesPath();
      final cpath = '$root/test_shifts_$stamp.db';
      final npath = '$root/test_notes_$stamp.db';
      final calendar = CalendarioDB.forTesting(factory: factory, path: cpath);
      final notes = NotasDB.forTesting(factory: factory, path: npath);
      addTearDown(() async {
        await notes.close();
        await calendar.closeDb();
        await factory.deleteDatabase(npath);
        await factory.deleteDatabase(cpath);
      });
      await calendar.addCuadranteItem(
        CuadranteDay(
          cuadranteName: 'Prueba',
          title: 'M',
          description: 'Día',
          startHour: '08:00',
          endHour: '16:00',
          color: '#ffffff',
          dateTime: DateTime(2030, 1, 1),
        ),
      );
      final day = (await calendar.getCuadranteList()).single;
      await calendar.undoRemovedShift(await calendar.removeWithUndo(day));
      expect((await calendar.getCuadranteList()).single.syncKey, day.syncKey);
      final id = await notes.insertNotas(Task(title: 'Prueba'));
      final token = await notes.moveToBin(await notes.select(id), 'test');
      await notes.close();
      await notes.restoreLocal(token, 'test');
      expect((await notes.getNotesFromDB()).single.title, 'Prueba');
    },
  );
}
