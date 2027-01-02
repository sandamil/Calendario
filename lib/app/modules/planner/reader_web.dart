import 'package:calendario2/config/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:js_interop';
import 'dart:typed_data';

@JS('calendarReadRoster')
external JSPromise<JSString> _read(
  JSUint8Array bytes,
  JSBoolean pdf, [
  JSBoolean table,
  JSNumber tiles,
]);
Future<String> readRoster(Uint8List bytes, bool pdf) async =>
    (await _read(bytes.toJS, pdf.toJS).toDart).toDart;

@JS('calendarSchedule')
external JSPromise<JSBoolean> _schedule(
  JSString endpoint,
  JSArray<JSNumber> times,
  JSString token,
  JSString api,
);
Future<bool> scheduleAgenda(String endpoint, List<int> times) async =>
    (await _schedule(
      endpoint.toJS,
      times.map((t) => t.toJS).toList().toJS,
      (Supabase.instance.client.auth.currentSession?.accessToken ?? '').toJS,
      SupabaseConfig.publishableKey.toJS,
    ).toDart).toDart;

Future<String> tableData(Uint8List bytes, bool pdf, {int tiles = 0}) async =>
    (await _read(bytes.toJS, pdf.toJS, true.toJS, tiles.toJS).toDart).toDart;

@JS('calendarRosterPhoto')
external JSPromise<JSUint8Array> _photo(JSUint8Array bytes);
Future<Uint8List> webPhoto(Uint8List bytes) async =>
    (await _photo(bytes.toJS).toDart).toDart;
