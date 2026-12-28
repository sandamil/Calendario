import 'package:calendario2/app/modules/ayuda/views/release_news.dart';
import 'package:calendario2/app/modules/ayuda/wiki/wiki_content.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('la wiki contiene la guía de cada novedad', () {
    for (final id in [
      'novedades',
      'permisos',
      'agenda-compartida',
      'pwa',
      'sincronizacion',
      'cuenta-recompensas',
      'backup',
      'widgets',
      'notas-ics',
      'notas-recordatorios',
    ]) {
      expect(wikiEntryById(id)?.pasos, isNotEmpty, reason: id);
    }
  });
  for (final fresh in [true, false]) {
    testWidgets('aviso único con primera visita = $fresh y apertura manual', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) {
              context = ctx;
              return const Scaffold();
            },
          ),
        ),
      );
      final popup = find.text('Novedades de Calendario');
      final first = ReleaseNews.check(context, firstVisit: fresh);
      await tester.pumpAndSettle();
      expect(popup, fresh ? findsNothing : findsOneWidget);
      if (!fresh) {
        await tester.tap(find.text('Entendido'));
        await tester.pumpAndSettle();
      }
      await first;
      await ReleaseNews.check(context, firstVisit: false);
      await tester.pumpAndSettle();
      expect(popup, findsNothing);
      final manual = ReleaseNews.show(context);
      await tester.pumpAndSettle();
      expect(popup, findsOneWidget);
      expect(find.text('Ver en la Wiki'), findsOneWidget);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();
      await manual;
    });
  }
}
