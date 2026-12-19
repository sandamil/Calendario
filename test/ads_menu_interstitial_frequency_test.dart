import 'package:calendario2/app/controllers/ads_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el intersticial del menú sale en la 7ª y luego cada 4 pulsaciones', () {
    for (var visit = 1; visit <= 6; visit++) {
      expect(
        CalendarioAds.shouldShowMenuInterstitialForVisit(visit),
        isFalse,
        reason: 'visita $visit gratuita',
      );
    }
    for (final visit in [7, 11, 15, 19, 23]) {
      expect(
        CalendarioAds.shouldShowMenuInterstitialForVisit(visit),
        isTrue,
        reason: 'visita $visit con intersticial',
      );
    }
    for (final visit in [8, 9, 10, 12, 13, 14, 16, 17, 18, 20]) {
      expect(
        CalendarioAds.shouldShowMenuInterstitialForVisit(visit),
        isFalse,
        reason: 'visita $visit sin intersticial',
      );
    }
  });
}
