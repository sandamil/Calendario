import 'package:calendario2/app/modules/festivos/services/festivos_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FestivosService.filterFestivos', () {
    final all = [
      Festivo(date: DateTime(2026, 1, 1), name: 'Año Nuevo', isRegional: false, counties: const []),
      Festivo(date: DateTime(2026, 1, 6), name: 'Reyes', isRegional: false, counties: const []),
      Festivo(date: DateTime(2026, 2, 28), name: 'Día de Andalucía', isRegional: true, counties: const ['ES-AN']),
      Festivo(date: DateTime(2026, 10, 9), name: 'Dia de la Comunitat Valenciana', isRegional: true, counties: const ['ES-VC']),
    ];

    test('sin comunidad solo incluye los nacionales', () {
      final result = FestivosService.filterFestivos(all, '');
      expect(result.map((f) => f.name), ['Año Nuevo', 'Reyes']);
    });

    test('con comunidad incluye nacionales + los de esa comunidad', () {
      final result = FestivosService.filterFestivos(all, 'ES-VC');
      expect(result.map((f) => f.name), [
        'Año Nuevo',
        'Reyes',
        'Dia de la Comunitat Valenciana',
      ]);
    });
  });

  group('EventoAnual.occurrenceInYear', () {
    test('un cumpleaños normal cae en su día', () {
      const evento = EventoAnual(id: '1', nombre: 'Ana', mes: 5, dia: 17, tipo: 'cumpleanos');
      expect(evento.occurrenceInYear(2026), DateTime(2026, 5, 17));
    });

    test('el 29 de febrero cae el 28 en años no bisiestos', () {
      const evento = EventoAnual(id: '2', nombre: 'Bisiesto', mes: 2, dia: 29, tipo: 'cumpleanos');
      expect(evento.occurrenceInYear(2026), DateTime(2026, 2, 28));
      expect(evento.occurrenceInYear(2028), DateTime(2028, 2, 29));
    });
  });
}
