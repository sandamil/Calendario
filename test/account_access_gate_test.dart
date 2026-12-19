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

    Future<void> setWalletEntries(
      int balance,
      List<DateTime> entryDates,
    ) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'calendario_reward_wallet_v1',
        jsonEncode({
          'balance': balance,
          'history': [
            for (final date in entryDates)
              {'points': 10, 'date': date.toIso8601String()},
          ],
        }),
      );
    }

    Future<void> setPeriodStart(DateTime start) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'account_access_period_start_v1',
        start.millisecondsSinceEpoch,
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

    test('el acceso por recompensas caduca a los 30 días sin ganar puntos en el periodo', () async {
      final now = DateTime.now();
      await setWalletEntries(
        50,
        List.filled(5, now.subtract(const Duration(days: 40))),
      );
      final code = await AccountAccessGate.earnedCode();
      expect(await AccountAccessGate.unlock(code), isTrue);

      await setPeriodStart(now.subtract(const Duration(days: 31)));
      expect(await AccountAccessGate.isUnlocked(), isFalse);
    });

    test('se renueva si en el periodo caducado se ganaron los puntos', () async {
      final now = DateTime.now();
      await setWalletEntries(100, [
        for (var i = 0; i < 5; i++) now.subtract(const Duration(days: 40)),
        for (var i = 0; i < 5; i++) now.subtract(const Duration(days: 15)),
      ]);
      final code = await AccountAccessGate.earnedCode();
      expect(await AccountAccessGate.unlock(code), isTrue);

      await setPeriodStart(now.subtract(const Duration(days: 31)));
      expect(await AccountAccessGate.isUnlocked(), isTrue);
    });

    test('tras caducar, reintroducir el código exige ganar los puntos del periodo actual', () async {
      final now = DateTime.now();
      await setWalletEntries(
        50,
        List.filled(5, now.subtract(const Duration(days: 40))),
      );
      final code = await AccountAccessGate.earnedCode();
      expect(await AccountAccessGate.unlock(code), isTrue);

      await setPeriodStart(now.subtract(const Duration(days: 31)));
      expect(await AccountAccessGate.isUnlocked(), isFalse);
      // El saldo histórico ya no basta: no hay puntos en el periodo actual.
      expect(await AccountAccessGate.unlock(code), isFalse);

      await setWalletEntries(100, [
        for (var i = 0; i < 5; i++) now.subtract(const Duration(days: 40)),
        for (var i = 0; i < 5; i++) now,
      ]);
      expect(await AccountAccessGate.unlock(code), isTrue);
      expect(await AccountAccessGate.isUnlocked(), isTrue);
    });

    test('normaliza guiones y espacios del código', () async {
      await setBalance(AccountAccessGate.requiredRewardPoints);
      final code = await AccountAccessGate.earnedCode();
      final messy = ' ${code.replaceAll('-', ' ').toLowerCase()} ';

      expect(await AccountAccessGate.unlock(messy), isTrue);
    });
  });
}
