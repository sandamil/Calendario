import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads_service.dart';

class AdsState {
  const AdsState({
    this.homeBanner,
    this.isLoading = false,
    this.isLoaded = false,
    this.attempts = 0,
    this.lastError,
    this.lastLoadDuration,
  });

  final BannerAd? homeBanner;
  final bool isLoading;
  final bool isLoaded;
  final int attempts;
  final String? lastError;
  final Duration? lastLoadDuration;
}

final adsProvider = NotifierProvider<AdsNotifier, AdsState>(AdsNotifier.new);

class AdsNotifier extends Notifier<AdsState> {
  DateTime? _lastHomeBannerAttemptAt;

  @override
  AdsState build() {
    ref.onDispose(() {
      final ad = state.homeBanner;
      if (ad != null) {
        unawaited(ad.dispose());
      }
    });

    return const AdsState();
  }

  /// Garantiza que haya un banner disponible sin solicitarlo
  /// repetidamente si ya está cargando o se encuentra cargado.
  Future<void> ensureHomeBanner() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    if (state.isLoading || state.isLoaded) return;

    // Enfriamiento entre intentos: reintentar tras cada navegación con
    // «No fill» provoca el error 1 (demasiadas solicitudes recientes).
    final now = DateTime.now();
    final lastAttempt = _lastHomeBannerAttemptAt;
    if (lastAttempt != null &&
        now.difference(lastAttempt) < const Duration(seconds: 30)) {
      return;
    }
    _lastHomeBannerAttemptAt = now;

    final nextAttempt = state.attempts + 1;
    final startedAt = now;

    state = AdsState(isLoading: true, attempts: nextAttempt);

    try {
      // El servicio completa el consentimiento UMP antes de solicitar anuncios.
      if (!await CalendarioAds.prepare()) {
        state = AdsState(attempts: nextAttempt);
        return;
      }
      final bannerUnitId = CalendarioAdUnits.homeBanner;
      if (bannerUnitId == null) {
        state = AdsState(attempts: nextAttempt);
        return;
      }
      debugPrint('[ADS] SDK inicializado. Unidad=$bannerUnitId');

      final adaptiveSize =
          await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(
            ScreenUtil().screenWidth.round(),
          );

      final ad = BannerAd(
        adUnitId: bannerUnitId,
        size: adaptiveSize ?? AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (loadedAd) {
            final elapsed = DateTime.now().difference(startedAt);

            debugPrint('[ADS] Banner cargado en ${elapsed.inMilliseconds} ms');

            state = AdsState(
              homeBanner: loadedAd as BannerAd,
              isLoaded: true,
              attempts: nextAttempt,
              lastLoadDuration: elapsed,
            );
          },
          onAdFailedToLoad: (failedAd, error) {
            final elapsed = DateTime.now().difference(startedAt);

            final responseInfo = error.responseInfo;
            final adapterDiagnostics =
                responseInfo?.adapterResponses
                    ?.map(
                      (adapter) =>
                          '${adapter.adapterClassName}: '
                          '${adapter.description} '
                          '(latency=${adapter.latencyMillis}ms, '
                          'error=${adapter.adError})',
                    )
                    .join(' | ') ??
                'sin datos de adaptadores';

            debugPrint(
              '[ADS] Error de carga: '
              'code=${error.code}, '
              'domain=${error.domain}, '
              'message=${error.message}, '
              'elapsedMs=${elapsed.inMilliseconds}, '
              'responseId=${responseInfo?.responseId}, '
              'mediationAdapter=${responseInfo?.mediationAdapterClassName}, '
              'adapters=[$adapterDiagnostics]',
            );

            unawaited(failedAd.dispose());

            state = AdsState(
              isLoading: false,
              attempts: nextAttempt,
              lastError: error.toString(),
              lastLoadDuration: elapsed,
            );
          },
          onAdImpression: (ad) {
            debugPrint('[ADS] IMPRESIÓN registrada para ${ad.adUnitId}');
          },
          onAdClicked: (ad) {
            debugPrint('[ADS] Clic en el banner');
          },
          onPaidEvent: (ad, valueMicros, precision, currencyCode) {
            debugPrint(
              '[ADS] Evento de ingresos: '
              'valueMicros=$valueMicros, '
              'precision=$precision, '
              'currency=$currencyCode',
            );
          },
        ),
      );

      state = AdsState(homeBanner: ad, isLoading: true, attempts: nextAttempt);

      await ad.load();
    } catch (error, stackTrace) {
      debugPrint('[ADS] Falló la inicialización o el inicio de carga: $error');
      debugPrintStack(stackTrace: stackTrace);

      final currentAd = state.homeBanner;
      if (currentAd != null) {
        unawaited(currentAd.dispose());
      }

      state = AdsState(
        isLoading: false,
        attempts: nextAttempt,
        lastError: error.toString(),
        lastLoadDuration: DateTime.now().difference(startedAt),
      );
    }
  }
}
