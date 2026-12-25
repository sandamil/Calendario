import 'dart:io';

import 'package:calendario2/app/modules/ajustes/views/pages/privacy_policy_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Política de privacidad: coherencia con el funcionamiento real', () {
    final inApp = PrivacyPolicyPage.privacyPolicyText;

    test(
      'la versión interna describe Supabase, no Firebase Auth/Firestore',
      () {
        expect(inApp, contains('Supabase'));
        expect(
          inApp,
          contains('No se utiliza Firebase Authentication ni Cloud Firestore'),
        );
        expect(inApp, isNot(contains('se alojan mediante Firebase')));
        expect(inApp, isNot(contains('No se sincronizan las notas')));
      },
    );

    test('describe que las notas compartidas sí se sincronizan', () {
      expect(inApp, contains('notas del calendario compartido'));
      expect(inApp, contains('se reanuda automáticamente al abrir la app'));
    });

    test('describe los campos locales que no se sincronizan', () {
      expect(inApp, contains('categorías'));
      expect(inApp, contains('completada'));
      expect(inApp, contains('coordenadas geográficas'));
    });

    test('no promete un borrado de cuenta que la app no ofrece', () {
      expect(inApp, contains('no incluye borrado automático'));
      expect(inApp, contains('ajatsoft@gmail.com'));
    });

    test('marca los datos legales pendientes del propietario', () {
      expect(inApp, contains('PENDIENTE DE COMPLETAR POR EL PROPIETARIO'));
    });

    test('la política externa coincide en lo esencial', () {
      final external = File('privacy-policy.md').readAsStringSync();
      expect(external, contains('Supabase'));
      expect(
        external,
        contains('No** se utiliza Firebase Authentication ni Cloud'),
      );
      expect(external, contains('ajatsoft@gmail.com'));
      expect(external, isNot(contains('se alojan mediante Firebase')));
      expect(external, isNot(contains('No se sincronizan las notas')));
      expect(external, contains('PENDIENTE DE COMPLETAR POR EL PROPIETARIO'));
    });
  });
}
