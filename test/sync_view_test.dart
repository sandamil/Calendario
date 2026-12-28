import 'package:calendario2/app/modules/sync/views/account_view.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:calendario2/app/modules/sync/views/sync_view.dart';

void main() {
  testWidgets('el cierre identifica la cuenta y permite cancelar', (
    tester,
  ) async {
    const user = User(
      id: 'u',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
      email: 'ana@example.org',
    );
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    for (final confirm in [false, true]) {
      final result = confirmSignOut(
        tester.element(find.byType(Scaffold)),
        user,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('ana@example.org'), findsOneWidget);
      await tester.tap(find.text(confirm ? 'Cerrar sesión' : 'Cancelar'));
      await tester.pumpAndSettle();
      expect(await result, confirm);
    }
  });

  testWidgets(
    'la pantalla de sincronización mantiene el modo local si Supabase no está disponible',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: SyncView()));
      await tester.pumpAndSettle();
      expect(find.text('Servicios en la nube no disponibles'), findsOneWidget);
      expect(find.textContaining('modo local'), findsOneWidget);
    },
  );
}
