import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

class AppLink {
  static const String androidAppPackageName = "ajat.calendario.turnos";
  static const String _playStoreUrl = "https://play.google.com/store/apps/details?id=$androidAppPackageName";
  static const String _appleStoreUrl = "https://apps.apple.com/tw/app/id*********";

  static const String githubOwnerName = "sandamil";
  static const String appRepoName = "Calendario";
  static const String appFilesRepoName = "CalendarioFiles";

  static const String tatGitHubRepoUrlString = "https://github.com/$githubOwnerName/$appRepoName";
  static const String privacyPolicyUrlString =
      'https://raw.githubusercontent.com/$githubOwnerName/$appFilesRepoName/main/privacy-policy.md';

  // TODO: set this to be a remote-config.
  static final feedbackBaseUrl =
      Uri.parse('https://docs.google.com/forms/d/e/1FAIpQLSc3JFQECAA6HuzqybasZEXuVf8_ClM0UZYFjpPvMwtHbZpzDA/viewform');

  static Uri feedbackUrl(String mainVersion, String log) => Uri.https(
        feedbackBaseUrl.host,
        feedbackBaseUrl.path,
        {
          "entry.978972557": ((!kIsWeb && defaultTargetPlatform == TargetPlatform.android)) ? "Android" : "IOS",
          "entry.823909330": mainVersion,
          "entry.517392071": log,
        },
      );

  static String get storeUrlString => ((!kIsWeb && defaultTargetPlatform == TargetPlatform.android)) ? _playStoreUrl : _appleStoreUrl;

  /// Abre la ficha de la tienda para valorar la app: en Android intenta
  /// primero el intent `market://` (abre la app de Play Store) y cae a la
  /// URL https si no hay quien lo resuelva. En iOS aún no hay ID de App
  /// Store configurado (ver [_appleStoreUrl]), así que no hace nada.
  static Future<void> openStoreReview() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final marketUri = Uri.parse('market://details?id=$androidAppPackageName');
      if (await canLaunchUrl(marketUri)) {
        await launchUrl(marketUri, mode: LaunchMode.externalApplication);
        return;
      }
      await launchUrl(Uri.parse(_playStoreUrl), mode: LaunchMode.externalApplication);
      return;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      if (_appleStoreUrl.contains('*')) return;
      await launchUrl(Uri.parse(_appleStoreUrl), mode: LaunchMode.externalApplication);
      return;
    }
    await launchUrl(Uri.parse(_playStoreUrl), mode: LaunchMode.externalApplication);
  }
}
