import 'package:calendario2/app/modules/sync/views/password_reset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('la contraseña nueva requiere ocho caracteres y confirmación', () {
    expect(passwordProblem('1234567', '1234567'), isNotNull);
    expect(passwordProblem('12345678', '12345679'), isNotNull);
    expect(passwordProblem('12345678', '12345678'), isNull);
  });
  testWidgets('sin enlace válido solo se permite solicitar el correo', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: PasswordReset()));
    expect(find.text('Guardar contraseña'), findsNothing);
    await tester.tap(find.text('Enviar enlace'));
    await tester.pumpAndSettle();
    expect(find.text('Introduce tu correo.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
