import 'package:calendario2/app/modules/sync/views/sync_view.dart';
import 'package:calendario2/config/supabase_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    supabaseInitialized = true;
    await Supabase.initialize(
      authOptions: const FlutterAuthClientOptions(
        detectSessionInUri: false,
        localStorage: EmptyLocalStorage(),
      ),
      url: 'https://example.supabase.co',
      publishableKey: 'test-anon-key',
    );
  });

  testWidgets('registro abierto sin código, anuncios ni cambios en el saldo', (
    tester,
  ) async {
    const wallet = '{"balance":7,"history":[]}';
    SharedPreferences.setMockInitialValues({
      'calendario_reward_wallet_v1': wallet,
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      const MaterialApp(home: SyncView(initialRegisterMode: true)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Registro abierto'), findsOneWidget);
    expect(find.text('Desbloquear acceso'), findsNothing);
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(find.text('Ya tengo cuenta: iniciar sesión'));
    await tester.pumpAndSettle();
    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('He olvidado mi contraseña'), findsOneWidget);
    expect(prefs.getString('calendario_reward_wallet_v1'), wallet);
  }, skip: const bool.fromEnvironment('CALENDARIO_REQUIRE_REWARDS'));

  testWidgets('al abrir el teclado el campo de código conserva el foco', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('calendario/consent'),
      (call) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('calendario/consent'),
        null,
      ),
    );
    tester.view.physicalSize = const Size(800, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    supabaseInitialized = true;

    await tester.pumpWidget(
      const MaterialApp(home: SyncView(requireRewards: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Acceso con cuenta no activado'), findsOneWidget);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);

    // Simula la apertura del teclado (cambia el padding del MediaQuery).
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();

    final editableAfter = tester.widget<EditableText>(
      find.byType(EditableText),
    );
    expect(editableAfter.focusNode.hasFocus, isTrue);
    expect(find.text('Desbloquear acceso'), findsOneWidget);
  });
}
