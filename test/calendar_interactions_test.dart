import 'package:calendario2/app/modules/home/widgets/calendar/agenda_handle.dart';
import 'package:calendario2/app/components/editor_guard.dart';
import 'package:calendario2/app/modules/sync/services/sync_merge_engine.dart';
import 'package:calendario2/app/modules/sync/views/conflict_review.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('Panel de agenda con 1000 entradas, reducir movimiento $dark', (
      tester,
    ) async {
      final sheet = DraggableScrollableController();
      addTearDown(sheet.dispose);
      int built = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: dark),
            child: Scaffold(
              body: DraggableScrollableSheet(
                initialChildSize: .23,
                minChildSize: .18,
                maxChildSize: .82,
                controller: sheet,
                builder: (_, scroll) => Column(
                  children: [
                    AgendaHandle(controller: sheet),
                    Expanded(
                      child: ListView.builder(
                        controller: scroll,
                        itemCount: 1000,
                        itemBuilder: (_, i) {
                          built++;
                          return ListTile(title: Text('Turno $i'));
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final handle = find.byType(AgendaHandle);
      expect(tester.getSize(handle).height, 48);
      await tester.tap(handle);
      await tester.pump();
      if (dark) {
        expect(sheet.size, .82);
      }
      await tester.pumpAndSettle();
      expect(sheet.size, .82);
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(built, lessThan(100));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(sheet.size, .23);
      await tester.drag(handle, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(sheet.size, .82);
    });

    testWidgets('Elegir dos de tres cambios, tema oscuro $dark', (
      tester,
    ) async {
      tester.view.physicalSize = dark
          ? const Size(320, 640)
          : const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ConflictChoices? result;
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? ThemeData.dark() : ThemeData.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(dark ? 1.4 : 1),
              disableAnimations: dark,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.push<ConflictChoices>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ConflictReview(
                        ids: ['a', 'b', 'c'],
                        details: {
                          'a': 'Turno · Trabajo\nEn este dispositivo · Mañana · 14/03\nCompartido · Tarde · 14/03',
                          'b': 'Nota · Familia\nEn este dispositivo · Cine · 15/03\nCompartido · Cena · 15/03',
                          'c': 'Turno · Trabajo\nEn este dispositivo · Noche\nCompartido · Libre',
                        },
                      ),
                    ),
                  );
                },
                child: const Text('Revisar'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Revisar'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Aplicar selección (0)'),
            )
            .onPressed,
        isNull,
      );
      final first = find.descendant(
        of: find.byKey(const ValueKey('a')),
        matching: find.text('Este dispositivo'),
      );
      await tester.scrollUntilVisible(first, 90);
      await tester.pumpAndSettle();
      await tester.tap(first);
      await tester.pumpAndSettle();
      final second = find.descendant(
        of: find.byKey(const ValueKey('b')),
        matching: find.text('Compartido'),
      );
      await tester.scrollUntilVisible(second, 90);
      await tester.pumpAndSettle();
      await tester.tap(second);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aplicar selección (2)'));
      await tester.pumpAndSettle();
      expect(result, {
        'a': SyncConflictResolution.keepThisDevice,
        'b': SyncConflictResolution.useSharedCopy,
      });
    });
  }
  testWidgets('Atrás permite conservar el editor y descartar una sola vez', (
    tester,
  ) async {
    int closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: ctx,
                builder: (_) => EditorGuard(
                  dirty: true,
                  onClosed: () => closed++,
                  child: const Text('Borrador'),
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seguir editando'));
    await tester.pumpAndSettle();
    expect(closed, 0);
    await tester.tapAt(const Offset(20, 30));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(closed, 1);
    expect(find.text('Borrador'), findsNothing);
  });
}
