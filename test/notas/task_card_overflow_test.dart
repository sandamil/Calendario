import 'package:calendario2/app/data/model/taskModel.dart';
import 'package:calendario2/app/modules/notas/views/widgets/taskCard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ubicación muy larga no desborda la tarjeta', (tester) async {
    // Pantalla de 360dp como un móvil real (ScreenUtil escala desde ahí).
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final note = Task(
      id: 1,
      title: 'Nota con ubicación larguísima',
      site:
          'NombreDelEstablecimientoConUnNombreExtremadamenteLargo · '
          'Calle de las Huertas número 123, 46001 Valencia, España, '
          'junto a la parada del autobús de la plaza del Ayuntamiento',
      startTimeMilliseconds: DateTime(2026, 12, 22, 10).millisecondsSinceEpoch,
      endTimeMilliseconds: DateTime(2026, 12, 22, 11).millisecondsSinceEpoch,
      latitude: 39.4699,
      longitude: -0.3763,
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(360, 800),
        builder: (context, _) => MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              child: ProviderScope(
                child: TaskCard(
                  noteData: note,
                  onTapAction: (_) {},
                  routeToNotas: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
