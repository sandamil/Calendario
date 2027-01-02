import 'package:calendario2/app/modules/ajustes/views/pages/about_page.dart';
import "package:calendario2/app/modules/ayuda/views/pages/feedback_screen.dart";
import "package:calendario2/app/modules/ayuda/wiki/wiki_screen.dart";
import "package:calendario2/app/modules/ajustes/views/pages/backup_screen.dart";
import "package:calendario2/app/modules/ajustes/views/pages/privacy_policy_page.dart";
import 'package:calendario2/app/data/local/my_shared_pref.dart';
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

  for (final dark in [false, true]) {
    testWidgets(
      'Copias, privacidad, wiki y comentarios en modo ${dark ? "oscuro" : "claro"}',
      (tester) async {
        tester.view.physicalSize = dark
            ? const Size(320, 640)
            : const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final screen in const <Widget>[
          AboutPage(),
          BackupScreen(),
          PrivacyPolicyPage(),
          WikiScreen(),
          FeedbackScreen(),
        ]) {
          await tester.pumpWidget(
            ProviderScope(
              child: ScreenUtilInit(
                designSize: const Size(375, 812),
                builder: (_, _) => MaterialApp(
                  theme: dark ? ThemeData.dark() : ThemeData.light(),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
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
          expect(find.byType(screen.runtimeType), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: screen.toStringShort(),
          );
        }
        final button = find.widgetWithText(FilledButton, 'Preparar correo');
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        await tester.enterText(
          find.byType(TextField),
          'Me gustaría mejorar la agenda',
        );
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      },
    );
  }
}
