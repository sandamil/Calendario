import 'package:calendario2/app/data/platform_files.dart';

import 'dart:typed_data';

abstract interface class RecoveryBackupPicker {
  Future<Uint8List?> pickBackupBytes();
  Future<bool> saveBytes(Uint8List bytes, String suggestedName);
}

class PlatformRecoveryBackupPicker implements RecoveryBackupPicker {
  const PlatformRecoveryBackupPicker();

  @override
  Future<Uint8List?> pickBackupBytes() async {
    final file = await PlatformFiles.pickJson();
    if (file == null) return null;
    return file;
  }

  @override
  Future<bool> saveBytes(Uint8List bytes, String suggestedName) async {
    return PlatformFiles.saveJson(
      dialogTitle: 'Guardar copia de recuperación',
      fileName: suggestedName,
      bytes: bytes,
      mimeType: 'application/octet-stream',
    );
  }
}
