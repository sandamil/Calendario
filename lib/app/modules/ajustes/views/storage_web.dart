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
);

Future<String> pushAction(String action, String endpoint, String key) async {
  try {
    return (await _push(action.toJS, endpoint.toJS, key.toJS).toDart).toDart;
  } catch (_) {
    return 'error';
  }
}
