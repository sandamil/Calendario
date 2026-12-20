import 'dart:convert';

import 'package:calendario2/app/controllers/ads_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String tcWithFirstBytes(List<int> bytes) {
    final segment2 = base64Url.encode(bytes);
    return 'core.$segment2.vendor';
  }

  test('la finalidad 1 encendida concede publicidad personalizada', () {
    expect(
      CalendarioAds.tcStringGrantsPurpose1(tcWithFirstBytes([0x80, 0, 0])),
      isTrue,
    );
  });

  test('sin la finalidad 1 no hay publicidad personalizada', () {
    expect(
      CalendarioAds.tcStringGrantsPurpose1(tcWithFirstBytes([0x40, 0, 0])),
      isFalse,
    );
    expect(
      CalendarioAds.tcStringGrantsPurpose1(tcWithFirstBytes([0, 0, 0])),
      isFalse,
    );
  });

  test('en el formato concatenado de UMP la finalidad 1 está en el byte 19', () {
    String merged(int byte19) {
      final bytes = List<int>.filled(25, 0);
      bytes[0] = 0x09;
      bytes[19] = byte19;
      return base64Url.encode(bytes);
    }

    expect(CalendarioAds.tcStringGrantsPurpose1(merged(0xff)), isTrue);
    expect(CalendarioAds.tcStringGrantsPurpose1(merged(0x80)), isTrue);
    expect(CalendarioAds.tcStringGrantsPurpose1(merged(0x00)), isFalse);
    expect(CalendarioAds.tcStringGrantsPurpose1(merged(0x40)), isFalse);
  });

  test('TCString ausente o inválido no concede', () {
    expect(CalendarioAds.tcStringGrantsPurpose1(null), isFalse);
    expect(CalendarioAds.tcStringGrantsPurpose1(''), isFalse);
    expect(CalendarioAds.tcStringGrantsPurpose1('garbage'), isFalse);
    expect(CalendarioAds.tcStringGrantsPurpose1('x.!!!.y'), isFalse);
  });
}
