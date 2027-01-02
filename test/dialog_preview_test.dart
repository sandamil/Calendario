import 'package:intl/date_symbol_data_local.dart';
import 'package:calendario2/app/components/custom_dialog.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));
  testWidgets(
    'La vista previa de la nota espera al usuario y no cierra otra ruta',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => MyCustomDialog.mostrarTask(
                  Task(
                    title: 'Turno del lunes',
                    notes: 'Recordatorio',
                    startTimeMilliseconds: DateTime(
                      2027,
                      3,
                      14,
                    ).millisecondsSinceEpoch,
                  ),
                  ctx,
                ),
                child: const Text('Ver nota'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ver nota'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Turno del lunes'), findsOneWidget);
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('Ver nota'), findsOneWidget);
    },
  );
}
