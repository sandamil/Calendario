import 'dart:js_interop';

@JS('calendarGoogleReady')
external JSPromise<JSAny?> _load();
@JS('calendarGoogleAccess')
external JSPromise<JSString> _access(JSString id, JSString scopes);
Future<void> prepareGoogle(String clientId) async {
  await _load().toDart.timeout(const Duration(seconds: 20));
}

Future<String> googleAccess(String clientId, List<String> scopes) async =>
    (await _access(
      clientId.toJS,
      scopes.join(' ').toJS,
    ).toDart.timeout(const Duration(minutes: 3))).toDart;
