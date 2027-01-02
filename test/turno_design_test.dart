import 'package:calendario2/app/modules/crearTurno/views/turno_form_view.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:calendario2/app/controllers/ads_provider.dart';
import 'package:calendario2/app/data/model/turno_type.dart';
import 'package:calendario2/app/modules/crearTurno/views/turno_view.dart';
import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Types extends TurnoTypesNotifier {
  @override
  Future<List<TurnoType>> build() async => [
    TurnoType(
      id: 1,
      title: 'N',
      description: 'Noche',
      startHour: '22:00',
      endHour: '06:00',
      reminderEnabled: true,
      color: 'ff7654c6',
    ),
    TurnoType(id: 2, title: 'L', description: 'Libre', color: '#36b989'),
  ];
}

void main() {
  for (final edit in [false, true]) {
    testWidgets('Formulario de turno estrecho, edición $edit', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final type = TurnoType(
        id: 1,
        title: 'N',
        description: 'Noche',
        startHour: '22:00',
        endHour: '06:00',
        reminderEnabled: true,
        color: 'ff7654c6',
      );
      await t.pumpWidget(
        ProviderScope(
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              theme: edit ? ThemeData.dark() : ThemeData.light(),
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
                child: TurnoFormView(turno: edit ? type : null),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.byTooltip(edit ? 'Guardar cambios' : 'Crear turno'),
        findsOneWidget,
      );
      expect(find.byTooltip('Cerrar'), findsOneWidget);
      if (edit) {
        expect(find.text('8 h · Termina al día siguiente'), findsOneWidget);
      }
      expect(
        find.text('Recordatorio del turno'),
        kIsWeb ? findsNothing : findsOneWidget,
      );
      await t.enterText(find.byType(TextField).first, 'Guardia');
      await t.pumpAndSettle();
      expect(find.text('Guardia'), findsNWidgets(2));
      expect(type.description, 'Noche');
      await t.ensureVisible(find.text('Color'));
      await t.tap(find.text('Color'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }

  test('Cerrar la principal libera el controlador sin consultar un estado eliminado', () {
    final c = ProviderContainer();
    c.read(adsProvider);
    c.dispose();
  });
  for (final dark in [true, false]) {
    testWidgets(
      'Tipos de turno con texto ampliado y cancelación de borrado, oscuro $dark',
      (t) async {
        t.view.physicalSize = const Size(320, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          ProviderScope(
            overrides: [turnoTypesProvider.overrideWith(_Types.new)],
            child: ScreenUtilInit(
              designSize: const Size(390, 844),
              builder: (_, _) => MaterialApp(
                theme: dark ? ThemeData.dark() : ThemeData.light(),
                home: const MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(1.4)),
                  child: TurnoView(),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byTooltip('Crear turno'), findsOneWidget);
        expect(find.text('22:00 – 06:00'), findsOneWidget);
        expect(find.byTooltip('Aviso activo'), findsOneWidget);
        expect(find.text('Sin horario'), findsOneWidget);
        await t.tap(find.byTooltip('Opciones de turno').first);
        await t.pumpAndSettle();
        await t.tap(find.text('Eliminar turno'));
        await t.pumpAndSettle();
        expect(find.textContaining('«Noche»'), findsOneWidget);
        await t.tap(find.text('Cancelar'));
        await t.pumpAndSettle();
        expect(find.text('Noche'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
