import 'package:flutter/services.dart';

Future<String> readRoster(Uint8List bytes, bool pdf) async =>
    throw UnsupportedError('Lector solo para PWA');
Future<bool> scheduleAgenda(String endpoint, List<int> times) async => false;

Future<String> tableData(Uint8List bytes, bool pdf) async =>
    (await const MethodChannel('calendario/roster')
        .invokeMethod<String>('read', {'bytes': bytes, 'pdf': pdf}))!;

Future<Uint8List> webPhoto(Uint8List bytes) async => bytes;
