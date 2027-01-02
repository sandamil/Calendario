import 'package:flutter/services.dart';

Future<String> readRoster(Uint8List bytes, bool pdf) async =>
    throw UnsupportedError('Lector solo para PWA');
Future<bool> scheduleAgenda(String endpoint, List<int> times) async => false;

Future<String> tableData(Uint8List bytes, bool pdf, {int tiles = 0}) async =>
    (await const MethodChannel('calendario/roster').invokeMethod<String>(
      'read',
      {'bytes': bytes, 'pdf': pdf, 'tiles': tiles},
    ))!;

Future<Uint8List> webPhoto(Uint8List bytes) async => bytes;
