import 'dart:convert';

import 'package:calendario2/app/modules/sync/services/account_access_gate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AccountAccessGate', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    Future<void> setBalance(int balance) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'calendario_reward_wallet_v1',
        jsonEncode({'balance': balance, 'history': []}),
      );
    }

    test('el código ganado es estable para una instalación', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'account_access_install_id_v1',
        'test-install-id-1234',
      );

      expect(
        await AccountAccessGate.earnedCode(),
        AccountAccessGate.deriveEarnedCode('test-install-id-1234'),
      );
    });

    test('desbloquea con el código ganado al alcanzar el saldo', () async {
      await setBalance(AccountAccessGate.requiredRewardPoints);
      expect(await AccountAccessGate.isUnlocked(), isFalse);

      final code = await AccountAccessGate.earnedCode();
      expect(await AccountAccessGate.unlock(code), isTrue);
      expect(await AccountAccessGate.isUnlocked(), isTrue);
      expect(await AccountAccessGate.unlockedMethod(), 'reward');
    });

    test('rechaza el código ganado por debajo del saldo necesario', () async {
      await setBalance(AccountAccessGate.requiredRewardPoints - 1);
      final code = await AccountAccessGate.earnedCode();

      expect(await AccountAccessGate.unlock(code), isFalse);
      expect(await AccountAccessGate.isUnlocked(), isFalse);
    });

    test('rechaza códigos incorrectos', () async {
      await setBalance(999);
      expect(await AccountAccessGate.unlock('NOPE-0000'), isFalse);
      expect(await AccountAccessGate.unlock(''), isFalse);
    });

    test('normaliza guiones y espacios del código', () async {
      await setBalance(AccountAccessGate.requiredRewardPoints);
      final code = await AccountAccessGate.earnedCode();
      final messy = ' ${code.replaceAll('-', ' ').toLowerCase()} ';

      expect(await AccountAccessGate.unlock(messy), isTrue);
    });
  });
}
