import 'package:calendario2/app/modules/ayuda/wiki/wiki_content.dart';
import 'package:calendario2/app/modules/ayuda/wiki/wiki_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Wiki: integridad del contenido', () {
    test('sin ids duplicados y con campos mínimos', () {
      final ids = wikiEntries.map((e) => e.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      for (final entry in wikiEntries) {
        expect(entry.title, isNotEmpty, reason: entry.id);
        expect(entry.section, isNotEmpty, reason: entry.id);
        expect(entry.description, isNotEmpty, reason: entry.id);
        expect(entry.pantalla, isNotEmpty, reason: entry.id);
        expect(entry.comoAcceder, isNotEmpty, reason: entry.id);
      }
    });

    test('todas las relacionadas existen', () {
      final ids = wikiEntries.map((e) => e.id).toSet();
      for (final entry in wikiEntries) {
        for (final rel in entry.relacionadas) {
          expect(ids, contains(rel), reason: '${entry.id} -> $rel');
        }
      }
    });

    test('hay una ficha por cada pantalla principal', () {
      for (final id in [
        'calendario-principal',
        'turnos',
        'notas',
        'notas-completar',
        'notas-categorias',
        'tiempo',
        'festivos',
        'eventos',
        'calendario-sistema',
        'sincronizacion',
        'backup',
        'widgets',
        'ajustes',
      ]) {
        expect(wikiEntryById(id), isNotNull, reason: id);
      }
    });
  });

  group('Wiki: buscador', () {
    test('ignora acentos y mayúsculas', () {
      final results = searchWiki('CUMPLEANOS');
      expect(results.map((e) => e.id), contains('eventos'));
      expect(searchWiki('cumpleaños').first.id, 'eventos');
    });

    test('encuentra por sinónimos (keywords)', () {
      expect(
        searchWiki('terminada').map((e) => e.id),
        contains('notas-completar'),
      );
      expect(
        searchWiki('google calendar').map((e) => e.id),
        contains('calendario-sistema'),
      );
      expect(
        searchWiki('restaurar datos').map((e) => e.id),
        contains('backup'),
      );
    });

    test('busca en títulos y contenido', () {
      expect(
        searchWiki('importar').map((e) => e.id),
        contains('calendario-sistema'),
      );
      expect(searchWiki('importar').map((e) => e.id), contains('notas-ics'));
      expect(searchWiki('festivos').map((e) => e.id), contains('festivos'));
    });

    test('sin resultados devuelve vacío (la UI sugiere términos)', () {
      expect(searchWiki('xqzwkj'), isEmpty);
      expect(searchWiki(''), isEmpty);
      expect(searchWiki('   '), isEmpty);
    });

    test('normalizeWikiText quita acentos y pasa a minúsculas', () {
      expect(normalizeWikiText('ÁÉÍÓÚ Ñandú'), 'aeiou nandu');
    });
  });

  group('Wiki: pantalla e índice', () {
    Widget wrap(Widget child) => ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => MaterialApp(home: child),
    );

    testWidgets('el índice muestra secciones y al buscar filtra', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const WikiScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Wiki de ayuda'), findsOneWidget);
      expect(find.text('Calendario principal'), findsWidgets);

      await tester.enterText(find.byType(TextField), 'cumpleanos');
      await tester.pumpAndSettle();

      expect(find.text('Eventos y cumpleaños'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la ficha muestra breadcrumb, pasos y relacionadas', (
      tester,
    ) async {
      await tester.pumpWidget(wrap(const WikiEntryScreen(entryId: 'festivos')));
      await tester.pumpAndSettle();

      expect(find.text('Calendario › Días festivos'), findsOneWidget);
      expect(find.textContaining('comunidad autónoma'), findsWidgets);
      await tester.scrollUntilVisible(find.text('Eventos y cumpleaños'), 240);
      expect(find.text('Eventos y cumpleaños'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
