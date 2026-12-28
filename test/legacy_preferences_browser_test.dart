@TestOn('browser')
library;

import 'package:calendario2/app/data/local/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart' as web;

void main() {
  test('La PWA migra el indicador de bienvenida sin borrar preferencias anteriores', () async {
    final storage = web.window.localStorage;
    final before = storage.getItem('GetStorage');
    addTearDown(() {
      if (before == null) {
        storage.removeItem('GetStorage');
      } else {
        storage.setItem('GetStorage', before);
      }
    });
    SharedPreferences.setMockInitialValues({});
    const original = '{"app_first_time_open":"true","extra":12}';
    storage.setItem('GetStorage', original);
    expect(await AppStorage.read(key: 'app_first_time_open'), 'true');
    expect(storage.getItem('GetStorage'), original);
    storage.setItem('GetStorage', '{');
    expect(await AppStorage.read(key: 'app_first_time_open'), 'true');
    expect(await AppStorage.read(key: 'missing'), '');
    expect(storage.getItem('GetStorage'), '{');
  });
}
