import 'package:get_storage/get_storage.dart';

Future<Object?> readLegacyPreference(String key) async {
  if (!await GetStorage.init()) return null;
  return GetStorage().read<Object>(key);
}
