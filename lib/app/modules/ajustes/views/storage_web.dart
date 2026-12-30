import 'package:calendario2/config/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<bool> storageWarning() async {
  try {
    final estimate = await web.window.navigator.storage.estimate().toDart;
    final limit = estimate.quota;
    return limit > 0 && (estimate.usage) >= limit * .85;
  } catch (_) {
    return false;
  }
}

@JS('calendarPush')
external JSPromise<JSString> _push(
  JSString action,
  JSString endpoint,
  JSString key,
  JSString token,
  JSString api,
);

Future<String> pushAction(String action, String endpoint, String key) async {
  try {
    final token = supabaseInitialized
        ? Supabase.instance.client.auth.currentSession?.accessToken
        : null;
    if (token == null) return 'login';
    return (await _push(
      action.toJS,
      endpoint.toJS,
      key.toJS,
      token.toJS,
      SupabaseConfig.publishableKey.toJS,
    ).toDart).toDart;
  } catch (_) {
    return 'error';
  }
}
