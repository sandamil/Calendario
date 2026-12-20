import 'dart:async';

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Unidades reales de Android creadas para la versión 3.1.0 (las antiguas
/// quedan para las versiones ya publicadas). iOS sigue con los IDs
/// oficiales de prueba de Google hasta crear sus unidades reales.
class CalendarioAdUnits {
  // Banner de la pantalla principal (home).
  static const androidHomeBanner = 'ca-app-pub-5849370961147264/3032379364';
  static const iosHomeBanner = 'ca-app-pub-3940256099942544/2934735716';

  // Banner de diálogos/hojas (AdBannerSlot).
  static const androidBanner = 'ca-app-pub-5849370961147264/3623406300';
  static const iosBanner = 'ca-app-pub-3940256099942544/2934735716';
  static const androidInterstitial = 'ca-app-pub-5849370961147264/6127472681';
  static const iosInterstitial = 'ca-app-pub-3940256099942544/4411468910';
  static const androidRewarded = 'ca-app-pub-5849370961147264/2889422481';
  static const iosRewarded = 'ca-app-pub-3940256099942544/1712485313';

  static String? get homeBanner =>
      _platform(androidHomeBanner, iosHomeBanner);

  static String? get banner => _platform(androidBanner, iosBanner);
  static String? get interstitial =>
      _platform(androidInterstitial, iosInterstitial);
  static String? get rewarded => _platform(androidRewarded, iosRewarded);

  static String? _platform(String android, String ios) {
    if (kIsWeb) return null;
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    if (defaultTargetPlatform == TargetPlatform.iOS) return ios;
    return null;
  }
}

class CalendarioAds {
  CalendarioAds._();

  static InterstitialAd? _menuAd;
  static RewardedAd? _rewardedAd;
  static bool _loadingMenu = false;
  static bool _loadingRewarded = false;
  static Completer<InterstitialAd?>? _menuLoadCompleter;
  static Completer<RewardedAd?>? _rewardedLoadCompleter;
  static const _menuVisitsPreferenceKey =
      'ads_menu_visits_since_interstitial_policy_v1';
  static const _freeMenuVisits = 6;
  static const _menuVisitsBetweenInterstitials = 4;

  /// Primeras [_freeMenuVisits] entradas gratis; después, un intersticial
  /// cada [_menuVisitsBetweenInterstitials] entradas (7ª, 11ª, 15ª…).
  @visibleForTesting
  static bool shouldShowMenuInterstitialForVisit(int menuVisits) =>
      menuVisits > _freeMenuVisits &&
      (menuVisits - _freeMenuVisits - 1) % _menuVisitsBetweenInterstitials == 0;

  static Future<InitializationStatus>? _sdkInitialization;
  static Future<bool>? _consentPreparation;
  static final ValueNotifier<bool> _adsAllowed = ValueNotifier(false);
  static final ValueNotifier<bool> _personalizedAdsConsent =
      ValueNotifier(false);

  static const MethodChannel _consentChannel = MethodChannel(
    'calendario/consent',
  );

  static ValueListenable<bool> get adsPermission => _adsAllowed;
  static bool get canRequestAds => _adsAllowed.value;

  static ValueListenable<bool> get personalizedAdsConsent =>
      _personalizedAdsConsent;
  static bool get hasPersonalizedAdsConsent => _personalizedAdsConsent.value;

  /// La API Dart de UMP no distingue «aceptado» de «rechazado» (ambos dejan
  /// `canRequestAds=true` con anuncios limitados). La señal fiable es el
  /// TCString que guarda el SDK nativo: su finalidad 1 (publicidad
  /// personalizada) es el primer bit del segundo segmento.
  @visibleForTesting
  static bool tcStringGrantsPurpose1(String? tcString) {
    if (tcString == null || tcString.isEmpty) return false;
    final parts = tcString.split('.');
    try {
      // Formato del SDK de UMP: el primer segmento concatena core (19
      // bytes) + finalidades; la finalidad 1 es el MSB del byte 19
      // (al consentir pasa de 0x00 a 0xff en ese byte).
      final firstBytes = base64Url.decode(base64Url.normalize(parts[0]));
      if (firstBytes.length > 19) {
        return (firstBytes[19] & 0x80) != 0;
      }
      // TCString IAB estándar: las finalidades van en el segundo segmento.
      if (parts.length < 2) return false;
      final bytes = base64Url.decode(base64Url.normalize(parts[1]));
      return bytes.isNotEmpty && (bytes[0] & 0x80) != 0;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> refreshPersonalizedAdsConsent() async {
    try {
      final tcString = await _consentChannel.invokeMethod<String>(
        'getTCString',
      );
      final granted = tcStringGrantsPurpose1(tcString);
      final segments = tcString?.split('.') ?? const [];
      String firstByte(int index) {
        if (index >= segments.length) return '-';
        try {
          final bytes = base64Url.decode(base64Url.normalize(segments[index]));
          return bytes.isEmpty
              ? '-'
              : bytes[0].toRadixString(16).padLeft(2, '0');
        } catch (_) {
          return 'err';
        }
      }

      final consentStatus = await ConsentInformation.instance
          .getConsentStatus();
      String segmentHex(int index, int maxBytes) {
        if (index >= segments.length) return '-';
        try {
          final bytes = base64Url.decode(base64Url.normalize(segments[index]));
          return bytes
              .take(maxBytes)
              .map((b) => b.toRadixString(16).padLeft(2, '0'))
              .join();
        } catch (_) {
          return 'err';
        }
      }

      debugPrint(
        '[ADS][UMP] TCString presente=${tcString != null && tcString.isNotEmpty} '
        'segments=${segments.map((s) => s.length).join(",")} '
        'seg1byte0=${firstByte(0)} seg2byte0=${firstByte(1)} '
        'seg1hex=${segmentHex(0, 25)} '
        'status=$consentStatus personalized=$granted',
      );
      _personalizedAdsConsent.value = granted;
      return granted;
    } catch (error) {
      debugPrint('[ADS][UMP] No se pudo leer el TCString: $error');
      _personalizedAdsConsent.value = false;
      return false;
    }
  }

  static Future<InitializationStatus> _initializeSdk() {
    return _sdkInitialization ??= MobileAds.instance.initialize();
  }

  /// Actualiza el consentimiento UMP antes de solicitar anuncios.
  ///
  /// Rechazar la personalización no implica necesariamente rechazar toda
  /// publicidad: UMP determina si se pueden servir anuncios contextuales,
  /// limitados o no personalizados según las opciones legales disponibles.
  static Future<bool> _requestConsent() {
    final completer = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((error) {
            if (error != null) {
              debugPrint('[ADS][UMP] Formulario: $error');
            }
          });
          final allowed = await ConsentInformation.instance.canRequestAds();
          debugPrint('[ADS][UMP] canRequestAds=$allowed');
          if (!completer.isCompleted) completer.complete(allowed);
        } catch (error, stackTrace) {
          debugPrint('[ADS][UMP] Error mostrando consentimiento: $error');
          debugPrintStack(stackTrace: stackTrace);
          final allowed = await _cachedConsentPermission();
          if (!completer.isCompleted) completer.complete(allowed);
        }
      },
      (error) async {
        debugPrint('[ADS][UMP] No se pudo actualizar consentimiento: $error');
        final allowed = await _cachedConsentPermission();
        if (!completer.isCompleted) completer.complete(allowed);
      },
    );
    return completer.future.timeout(
      const Duration(seconds: 25),
      onTimeout: () async => _cachedConsentPermission(),
    );
  }

  /// Vuelve a mostrar las opciones de privacidad de UMP (si la región lo
  /// requiere) para que quien rechazó pueda cambiar su consentimiento sin
  /// reinstalar. Si pasa a permitir anuncios, se reinicializa la preparación.
  static Future<void> showPrivacyOptions() async {
    final completer = Completer<bool>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        try {
          await ConsentForm.showPrivacyOptionsForm((error) {
            if (error != null) {
              debugPrint('[ADS][UMP] Opciones de privacidad: $error');
            }
          });
          final allowed = await ConsentInformation.instance.canRequestAds();
          if (!completer.isCompleted) completer.complete(allowed);
        } catch (error, stackTrace) {
          debugPrint('[ADS][UMP] Error en opciones de privacidad: $error');
          debugPrintStack(stackTrace: stackTrace);
          if (!completer.isCompleted) {
            completer.complete(_adsAllowed.value);
          }
        }
      },
      (error) async {
        debugPrint('[ADS][UMP] No se pudo actualizar consentimiento: $error');
        if (!completer.isCompleted) {
          completer.complete(await _cachedConsentPermission());
        }
      },
    );
    final allowed = await completer.future.timeout(
      const Duration(seconds: 25),
      onTimeout: () async => _cachedConsentPermission(),
    );
    _adsAllowed.value = allowed;
    await refreshPersonalizedAdsConsent();
    if (allowed) {
      _consentPreparation = null;
      await prepare();
    }
  }

  static Future<bool> _cachedConsentPermission() async {
    try {
      return await ConsentInformation.instance.canRequestAds();
    } catch (error) {
      debugPrint('[ADS][UMP] No se pudo comprobar permiso: $error');
      return false;
    }
  }

  /// Debe completarse antes de cargar banners, intersticiales o rewarded.
  static Future<bool> prepare() async {
    if (CalendarioAdUnits.banner == null) return false;
    final pending = _consentPreparation ??= _prepareOnce();
    try {
      final allowed = await pending;
      _adsAllowed.value = allowed;
      if (!allowed) _consentPreparation = null;
      return allowed;
    } catch (error, stackTrace) {
      debugPrint('[ADS] Preparación fallida: $error');
      debugPrintStack(stackTrace: stackTrace);
      _adsAllowed.value = false;
      _consentPreparation = null;
      return false;
    }
  }

  static Future<bool> _prepareOnce() async {
    final allowed = await _requestConsent();
    if (!allowed) {
      _adsAllowed.value = false;
      debugPrint('[ADS] UMP no autoriza solicitudes de anuncios.');
      return false;
    }
    await _initializeSdk();
    _adsAllowed.value = true;
    await refreshPersonalizedAdsConsent();
    await preload();
    return true;
  }

  static Future<void> preload() async {
    if (!await _cachedConsentPermission()) return;
    await Future.wait<Object?>([_loadMenuInterstitial(), _loadRewarded()]);
  }

  static Future<InterstitialAd?> _loadMenuInterstitial() async {
    final unit = CalendarioAdUnits.interstitial;
    if (unit == null) return null;
    if (_menuAd != null) return _menuAd;
    if (_loadingMenu) {
      return _menuLoadCompleter?.future ?? Future<InterstitialAd?>.value();
    }

    _loadingMenu = true;
    final completer = Completer<InterstitialAd?>();
    _menuLoadCompleter = completer;
    try {
      await InterstitialAd.load(
        adUnitId: unit,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _menuAd = ad;
            _loadingMenu = false;
            if (!completer.isCompleted) completer.complete(ad);
          },
          onAdFailedToLoad: (error) {
            _loadingMenu = false;
            debugPrint('[ADS] Interstitial no disponible: $error');
            if (!completer.isCompleted) completer.complete(null);
          },
        ),
      );
    } catch (error) {
      _loadingMenu = false;
      debugPrint('[ADS] Error preparando interstitial: $error');
      if (!completer.isCompleted) completer.complete(null);
    }
    return completer.future;
  }

  static Future<void> showMenuInterstitial({
    required VoidCallback onComplete,
  }) async {
    late final int menuVisits;
    try {
      final preferences = await SharedPreferences.getInstance();
      menuVisits = (preferences.getInt(_menuVisitsPreferenceKey) ?? 0) + 1;
      await preferences.setInt(_menuVisitsPreferenceKey, menuVisits);
    } catch (error) {
      debugPrint('[ADS] No se pudo guardar el contador de menú: $error');
      onComplete();
      return;
    }

    final shouldShowAd = shouldShowMenuInterstitialForVisit(menuVisits);
    debugPrint(
      '[ADS] Entrada al menú #$menuVisits; interstitial=$shouldShowAd',
    );
    if (!shouldShowAd) {
      onComplete();
      return;
    }

    final allowed = await prepare();
    if (!allowed) {
      onComplete();
      return;
    }

    final ad = _menuAd ?? await _loadMenuInterstitial();
    if (ad == null) {
      onComplete();
      unawaited(_loadMenuInterstitial());
      return;
    }

    _menuAd = null;
    var completed = false;
    void finish() {
      if (completed) return;
      completed = true;
      onComplete();
      unawaited(_loadMenuInterstitial());
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shownAd) {
        shownAd.dispose();
        finish();
      },
      onAdFailedToShowFullScreenContent: (shownAd, error) {
        debugPrint('[ADS] No se pudo mostrar interstitial: $error');
        shownAd.dispose();
        finish();
      },
    );
    ad.show();
  }

  static Future<RewardedAd?> _loadRewarded() async {
    final unit = CalendarioAdUnits.rewarded;
    if (unit == null) return null;
    if (_rewardedAd != null) return _rewardedAd;
    if (_loadingRewarded) {
      return _rewardedLoadCompleter?.future ?? Future<RewardedAd?>.value();
    }

    _loadingRewarded = true;
    final completer = Completer<RewardedAd?>();
    _rewardedLoadCompleter = completer;
    try {
      await RewardedAd.load(
        adUnitId: unit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _rewardedAd = ad;
            _loadingRewarded = false;
            if (!completer.isCompleted) completer.complete(ad);
          },
          onAdFailedToLoad: (error) {
            _loadingRewarded = false;
            debugPrint('[ADS] Rewarded no disponible: $error');
            if (!completer.isCompleted) completer.complete(null);
          },
        ),
      );
    } catch (error) {
      _loadingRewarded = false;
      debugPrint('[ADS] Error preparando rewarded: $error');
      if (!completer.isCompleted) completer.complete(null);
    }
    return completer.future;
  }

  /// La recompensa solo se comunica desde el callback oficial del SDK.
  static Future<bool> showRewarded({
    required void Function(int points) onRewardEarned,
  }) async {
    if (!await prepare()) return false;
    if (!await refreshPersonalizedAdsConsent()) return false;
    final ad = _rewardedAd ?? await _loadRewarded();
    if (ad == null) return false;

    _rewardedAd = null;
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shownAd) {
        shownAd.dispose();
        unawaited(_loadRewarded());
      },
      onAdFailedToShowFullScreenContent: (shownAd, error) {
        debugPrint('[ADS] No se pudo mostrar rewarded: $error');
        shownAd.dispose();
        unawaited(_loadRewarded());
      },
    );
    ad.show(
      onUserEarnedReward: (shownAd, reward) {
        if (earned) return;
        earned = true;
        onRewardEarned(10);
      },
    );
    return true;
  }
}
