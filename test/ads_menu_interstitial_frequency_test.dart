import 'package:calendario2/app/controllers/ads_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el intersticial del menú sale cada 7 pulsaciones, siempre', () {
    for (var visit = 1; visit <= 6; visit++) {
      expect(
        CalendarioAds.shouldShowMenuInterstitialForVisit(visit),
        isFalse,
        reason: 'visita $visit gratuita',
      );
    }
    for (final visit in [7, 14, 21, 28, 35, 42]) {
      expect(
        CalendarioAds.shouldShowMenuInterstitialForVisit(visit),
        isTrue,
        reason: 'visita $visit con intersticial',
      );
    }
    for (final visit in [8, 13, 15, 20, 22, 27, 29, 34, 36]) {
      expect(
        CalendarioAds.shouldShowMenuInterstitialForVisit(visit),
        isFalse,
        reason: 'visita $visit sin intersticial',
      );
    }
  });
}
