import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/app/modules/boarding/views/boarding_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MySharedPref.init();
  });

  testWidgets(
    'el botón OK del último panel queda por encima de la barra de navegación virtual',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: ScreenUtilInit(
            designSize: const Size(375, 812),
            builder: (_, _) => MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  viewPadding: const EdgeInsets.only(bottom: 48),
                  padding: const EdgeInsets.only(bottom: 48),
                ),
                child: child!,
              ),
              home: const BoardingView(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 9 páginas: avanzar hasta la de configuración/tema.
      for (var i = 0; i < 8; i++) {
        await tester.tap(find.byIcon(Icons.arrow_forward));
        await tester.pumpAndSettle();
      }

      final okRect = tester.getRect(find.text('OK'));
      expect(okRect.bottom, lessThanOrEqualTo(932 - 48));
    },
  );
}
