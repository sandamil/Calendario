import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:calendario2/app/data/local/my_shared_pref.dart';
import 'package:calendario2/app/modules/ajustes/views/ajustes_view.dart';
import 'package:calendario2/app/modules/sync/providers/auth_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MySharedPref.init();
  });

  Widget buildApp({bool loggedIn = false, bool compact = false}) {
    const fakeUser = User(
      id: '00000000-0000-0000-0000-000000000001',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      email: 'test@example.com',
      createdAt: '2026-01-15T10:00:00Z',
    );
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
          path: '/cuenta',
          builder: (_, _) =>
              Scaffold(appBar: AppBar(), body: const Text('CUENTA_VIEW')),
        ),
        GoRoute(
          path: '/informes',
          builder: (_, _) =>
              Scaffold(appBar: AppBar(), body: const Text('INFORMES')),
        ),
      ],
    );
    return ProviderScope(
      overrides: loggedIn
          ? [
              authUserProvider.overrideWith(
                (ref) => Stream<User?>.value(fakeUser),
              ),
            ]
          : const [],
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
          theme: compact ? ThemeData.dark() : ThemeData.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: compact,
              textScaler: TextScaler.linear(compact ? 1.5 : 1),
            ),
            child: child!,
          ),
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

  testWidgets(
    'con sesión iniciada Ajustes muestra Cuenta en vez de Login/Registro',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildApp(loggedIn: true));
      await tester.pumpAndSettle();

      expect(find.text('test@example.com'), findsOneWidget);
      expect(find.text('Login'), findsNothing);
      expect(find.text('Registro'), findsNothing);

      await tester.ensureVisible(find.text('test@example.com'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('test@example.com'));
      await tester.pumpAndSettle();
      expect(find.text('CUENTA_VIEW'), findsOneWidget);
    },
  );

  testWidgets('Tema persistente y opciones de plataforma con texto ampliado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(buildApp(loggedIn: true, compact: true));
    await tester.pumpAndSettle();
    final light = MySharedPref.getThemeIsLight();
    await tester.tap(find.text('Tema'));
    await tester.pumpAndSettle();
    expect(MySharedPref.getThemeIsLight(), !light);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(buildApp(loggedIn: true, compact: true));
    await tester.pumpAndSettle();
    expect(find.text(light ? 'Oscuro' : 'Claro'), findsOneWidget);
    expect(
      find.text('Calendario del sistema'),
      kIsWeb ? findsNothing : findsOneWidget,
    );
    expect(
      find.text('Opciones de privacidad'),
      kIsWeb ? findsNothing : findsOneWidget,
    );
    expect(find.text('Política de privacidad'), findsOneWidget);
    await tester.ensureVisible(find.text('Mis calendarios'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mis calendarios'));
    await tester.pumpAndSettle();
    expect(find.text('SYNC mode=null'), findsOneWidget);
  });
}
