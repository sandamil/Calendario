import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/app/modules/ajustes/views/ajustes_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MySharedPref.init();
  });

  Widget buildApp() {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => AjustesView()),
        GoRoute(
          path: '/sincronizacion',
          builder: (_, state) => Scaffold(
            appBar: AppBar(),
            body: Text('SYNC mode=${state.uri.queryParameters['mode']}'),
          ),
        ),
        GoRoute(
          path: '/informes',
          builder: (_, _) => Scaffold(
            appBar: AppBar(),
            body: const Text('INFORMES'),
          ),
        ),
      ],
    );
    return ProviderScope(
      child: ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp.router(
          locale: const Locale('es', 'ES'),
          supportedLocales: const [Locale('es', 'ES')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: router,
        ),
      ),
    );
  }

  testWidgets('los botones de ajustes enlazan a sync e informes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    expect(find.text('Valora esta app'), findsOneWidget);
    expect(find.text('rate_this_app'), findsNothing);

    await tester.ensureVisible(find.text('Login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.text('SYNC mode=null'), findsOneWidget);

    GoRouter.of(tester.element(find.text('SYNC mode=null'))).pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Registro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registro'));
    await tester.pumpAndSettle();
    expect(find.text('SYNC mode=register'), findsOneWidget);

    GoRouter.of(tester.element(find.text('SYNC mode=register'))).pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Exportar Pdf'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exportar Pdf'));
    await tester.pumpAndSettle();
    expect(find.text('INFORMES'), findsOneWidget);
  });
}
