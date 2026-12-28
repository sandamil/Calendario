import 'package:calendario2/app/modules/rewards/views/rewards_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'sin anuncios activados el botón Ver avisa del consentimiento necesario',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) =>
                const MaterialApp(home: RewardsView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ver'), findsOneWidget);
      expect(
        find.textContaining('el consentimiento de anuncios tiene que estar'),
        findsOneWidget,
      );

      await tester.tap(find.text('Ver'));
      await tester.pumpAndSettle();

      expect(find.text('Activa los anuncios para continuar'), findsOneWidget);
      expect(find.text('Activar anuncios'), findsOneWidget);

      await tester.tap(find.text('Ahora no'));
      await tester.pumpAndSettle();
      expect(find.text('Activa los anuncios para continuar'), findsNothing);
    },
  );
}
