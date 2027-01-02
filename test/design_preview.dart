import 'home/agenda_fixture.dart';

import 'package:calendario2/app/modules/home/providers/calendar_providers.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/calendar_agenda_view.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/agenda_handle.dart';
import 'package:calendario2/app/modules/notas/widgets/category_selector.dart';
import 'package:calendario2/app/modules/sync/services/spaces.dart';
import 'package:calendario2/app/modules/roster/photo.dart';
import 'package:calendario2/app/modules/sync/views/conflict_review.dart';
import 'package:calendario2/app/modules/home/widgets/calendar/calendar_entry_sheet.dart';
import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/config/theme/my_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await MySharedPref.init();
    await initializeDateFormatting('es_ES');
    await (FontLoader('Roboto')
          ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final dark in [false, true]) {
    for (final kind in [
      'conflictos',
      'recorte',
      'nota',
      'agenda',
      'menu-turno',
    ]) {
      testWidgets('$kind · oscuro $dark', (tester) async {
        tester.view.physicalSize = dark
            ? const Size(320, 640)
            : const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final example = img.Image(width: 720, height: 360);
        img.fill(example, color: img.ColorRgb8(242, 245, 251));
        for (int i = 0; i < 6; i++) {
          img.drawString(
            example,
            i == 0
                ? 'Lu  Ma  Mi  Ju  Vi  Sa  Do'
                : ' M   T   N   L   L   M   T',
            font: img.arial48,
            x: 32,
            y: 60 * i,
            color: img.ColorRgb8(32, 74, 130),
          );
        }
        final controller = DraggableScrollableController();
        addTearDown(controller.dispose);
        final screen = switch (kind) {
          'menu-turno' => const Scaffold(
            body: SafeArea(child: CalendarAgendaView(showAddActions: false)),
          ),
          'recorte' => CropRoster(img.encodeJpg(example)),
          'agenda' => Scaffold(
            body: DraggableScrollableSheet(
              initialChildSize: .82,
              minChildSize: .18,
              maxChildSize: .82,
              controller: controller,
              builder: (_, scroll) => Material(
                child: Column(
                  children: [
                    AgendaHandle(controller: controller),
                    Expanded(
                      child: ListView.builder(
                        controller: scroll,
                        itemCount: 1000,
                        itemBuilder: (_, index) => ListTile(
                          leading: const Icon(Icons.schedule),
                          title: Text('Turno ${index + 1}'),
                          subtitle: const Text('08:00 – 16:00 · Trabajo'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          'nota' => Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () =>
                    openCalendarEntry(ctx, DateTime(2027, 3, 14), note: true),
                child: const Text('Abrir'),
              ),
            ),
          ),
          _ => const ConflictReview(
            ids: ['a', 'b'],
            details: {
              'a': 'Turno · Trabajo\nEn este dispositivo · Mañana · 14/03\nCompartido · Tarde · 14/03',
              'b': 'Nota · Familia\nEn este dispositivo · Cine · 15/03\nCompartido · Cena · 15/03',
            },
          ),
        };
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              cuadranteMapProvider.overrideWith(DemoCalendarMapNotifier.new),
              focusedMonthProvider.overrideWith(DemoFocusedDayNotifier.new),
              notasProvider.overrideWith(DemoSampleNotesNotifier.new),
              categoryLoaderProvider.overrideWithValue(() async => []),
              activeSpacesProvider.overrideWith((ref) => null),
              spacesProvider.overrideWith((ref) async => null),
            ],
            child: ScreenUtilInit(
              designSize: const Size(390, 844),
              builder: (_, _) => MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: MyTheme.getThemeData(isLight: !dark),
                builder: (ctx, child) => MediaQuery(
                  data: MediaQuery.of(ctx).copyWith(
                    textScaler: TextScaler.linear(dark ? 1.4 : 1),
                    disableAnimations: dark,
                  ),
                  child: child!,
                ),
                home: screen,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (kind == 'recorte') {
          final image = tester.widget<Image>(find.byType(Image));
          await tester.runAsync(() async {
            await precacheImage(
              image.image,
              tester.element(find.byType(Image)),
            );
          });
          await tester.pumpAndSettle();
        }
        if (kind == 'conflictos') {
          await tester.tap(find.text('Este dispositivo').first);
          await tester.pumpAndSettle();
        }
        if (kind == 'menu-turno') {
          await tester.tap(find.byTooltip('Acciones del turno'));
          await tester.pumpAndSettle();
        }
        if (kind == 'nota') {
          await tester.tap(find.text('Abrir'));
          await tester.pumpAndSettle();
        }
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            '../build/design/$kind-${dark ? "oscuro" : "claro"}.png',
          ),
        );
      });
    }
  }
}
