import 'dart:js_interop';
import 'dart:typed_data';

@JS('calendarReadRoster')
external JSPromise<JSString> _read(JSUint8Array bytes, JSBoolean pdf);
Future<String> readRoster(Uint8List bytes, bool pdf) async =>
    (await _read(bytes.toJS, pdf.toJS).toDart).toDart;

@JS('calendarSchedule')
external JSPromise<JSBoolean> _schedule(
  JSString endpoint,
  JSArray<JSNumber> times,
);
Future<bool> scheduleAgenda(String endpoint, List<int> times) async =>
    (await _schedule(
      endpoint.toJS,
      times.map((t) => t.toJS).toList().toJS,
    ).toDart).toDart;
