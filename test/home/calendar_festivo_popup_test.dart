import 'package:calendario2/app/data/model/cuadrante_day.dart';
import 'package:calendario2/app/data/model/task_model.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/dialog_on_long_press_calendar.dart';
import 'package:calendario2/config/theme/my_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyMapNotifier extends CuadranteMapNotifier {
  @override
  Map<DateTime, List<CuadranteDay>> build() => {};
}

class _EmptyNotesNotifier extends NotasNotifier {
  @override
  List<Task> build() => [];
}

Future<void> _pumpSheet(
  WidgetTester tester, {
  required List<String> festivoNombres,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        cuadranteMapProvider.overrideWith(_EmptyMapNotifier.new),
        notasProvider.overrideWith(_EmptyNotesNotifier.new),
      ],
      child: ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          home: Scaffold(
            body: CalendarDaySheet(
              selectedDate: DateTime(2026, 12, 25),
              getCuadrante: Future.value(<DateTime, List<CuadranteDay>>{}),
              arrowX: 100,
              pointerOnTop: true,
              festivoNombres: festivoNombres,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('popup de día festivo: nombre visible y número en rojo', (
    tester,
  ) async {
    await _pumpSheet(tester, festivoNombres: ['Navidad']);

    expect(find.text('Navidad'), findsOneWidget);
    final dayNumber = tester.widget<Text>(find.text('25').first);
    expect(dayNumber.style?.color, const Color(0xFFD32F2F));
    expect(tester.takeException(), isNull);
  });

  testWidgets('popup de día normal: sin nombre y número en color primario', (
    tester,
  ) async {
    await _pumpSheet(tester, festivoNombres: const []);

    expect(find.text('Navidad'), findsNothing);
    final dayNumber = tester.widget<Text>(find.text('25').first);
    expect(dayNumber.style?.color, primaryColor);
    expect(tester.takeException(), isNull);
  });
}
