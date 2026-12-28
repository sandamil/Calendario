import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

/// Usar bytes también en la web, donde no existe una ruta de archivo local.
abstract final class PlatformFiles {
  static Future<Uint8List?> pickJson() => _pick(['json']);
  static Future<Uint8List?> pickCalendar() => _pick(['ics', 'txt']);
  static Future<Uint8List?> _pick(List<String> extensions) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (file == null) return null;
    return file.readAsBytes();
  }

  static Future<bool> saveJson({
    required Uint8List bytes,
    required String fileName,
    required String dialogTitle,
    String mimeType = 'application/json',
  }) async {
    final path = await FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
    return path != null;
  }

  static ShareParams attachment(
    Uint8List bytes, {
    required String name,
    required String mimeType,
    String? title,
    String? subject,
    String? text,
  }) => ShareParams(
    files: [XFile.fromData(bytes, name: name, mimeType: mimeType)],
    fileNameOverrides: [name],
    title: title,
    subject: subject,
    text: text,
  );
  static Future<ShareResult> share(
    Uint8List bytes, {
    required String name,
    required String mimeType,
    String? title,
    String? subject,
    String? text,
  }) => SharePlus.instance.share(
    attachment(
      bytes,
      name: name,
      mimeType: mimeType,
      title: title,
      subject: subject,
      text: text,
    ),
  );
}
