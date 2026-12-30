import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

Future<void> prepareGoogle(String clientId) => GoogleSignInPlatform.instance
    .init(InitParameters(serverClientId: clientId));
Future<String> googleAccess(String clientId, List<String> scopes) async {
  final grant = await GoogleSignInPlatform.instance
      .clientAuthorizationTokensForScopes(
        ClientAuthorizationTokensForScopesParameters(
          request: AuthorizationRequestDetails(
            scopes: scopes,
            userId: null,
            email: null,
            promptIfUnauthorized: true,
          ),
        ),
      );
  if (grant == null) throw const FormatException('Google no concedió acceso.');
  return grant.accessToken;
}
