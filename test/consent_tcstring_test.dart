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

  test('TCString ausente o inválido no concede', () {
    expect(CalendarioAds.tcStringGrantsPurpose1(null), isFalse);
    expect(CalendarioAds.tcStringGrantsPurpose1(''), isFalse);
    expect(CalendarioAds.tcStringGrantsPurpose1('garbage'), isFalse);
    expect(CalendarioAds.tcStringGrantsPurpose1('x.!!!.y'), isFalse);
  });
}
