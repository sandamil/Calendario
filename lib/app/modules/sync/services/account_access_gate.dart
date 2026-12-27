import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

/// Estado del acceso por recompensas para la pantalla de cuenta.
class RewardAccessStatus {
  const RewardAccessStatus({
    required this.totalBalance,
    required this.earnedInCurrentPeriod,
    required this.periodStart,
    required this.periodEnd,
    required this.isActive,
  });

  /// Saldo total de la cartera (histórico, nunca caduca).
  final int totalBalance;

  /// Puntos ganados dentro del periodo actual de 30 días.
  /// Antes del primer desbloqueo equivale al saldo total.
  final int earnedInCurrentPeriod;

  final DateTime? periodStart;
  final DateTime? periodEnd;

  /// Si el acceso por recompensas está activo ahora mismo.
  final bool isActive;
}

/// Puerta de acceso al login/registro de la app.
///
/// La pantalla de cuenta está desactivada por defecto. Se activa
/// introduciendo un código de acceso, que se puede obtener de dos formas:
///
/// 1. Ganándolo: al alcanzar [requiredRewardPoints] en la cartera de
///    recompensas (10 puntos por vídeo → 5 vídeos) la app muestra un
///    código único para este dispositivo. Ese acceso dura un periodo de
///    30 días y se renueva ganando otros [requiredRewardPoints] dentro del
///    periodo; si caduca, hay que volver a ganarlos.
/// 2. Con un código facilitado por el administrador: no caduca. Solo se
///    guardan los hashes SHA-256 de los códigos válidos, nunca en claro.
///
/// OJO: es una barrera de producto (monetización/adopción), no de seguridad:
/// el registro de Supabase sigue existiendo en el servidor (con sus RLS) y
/// un cliente modificado podría saltarse esta puerta. Sirve para que el
/// flujo normal de la app solo ofrezca cuentas a quien lo haya ganado.
abstract final class AccountAccessGate {
  // Temporary open registration. Never persist an unlock or consume rewards.
  static const requireRewards = bool.fromEnvironment(
    'CALENDARIO_REQUIRE_REWARDS',
    defaultValue: false,
  );

  /// Puntos de recompensa por periodo de 30 días.
  /// Cada vídeo recompensado da 10 puntos: 50 puntos = 5 vídeos/mes.
  /// Ajustable tras observar conversión/abandono.
  static const int requiredRewardPoints = 50;

  static const int rewardPointsPerVideo = 10;

  static const Duration _periodDuration = Duration(days: 30);

  static const _unlockedKey = 'account_access_unlocked_v1';
  static const _methodKey = 'account_access_method_v1';
  static const _installIdKey = 'account_access_install_id_v1';
  static const _periodStartKey = 'account_access_period_start_v1';
  static const _periodGrantedKey = 'account_access_period_granted_v1';
  static const _walletKey = 'calendario_reward_wallet_v1';

  // Secreto (solo ofuscación) para derivar el código ganado por dispositivo.
  static const _earnedCodeSecret = 'calendario-access-v1';

  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Hashes SHA-256 de los códigos de administrador válidos
  /// (formato AJAT-XXXX-XXXX, normalizados sin guiones). Los códigos en
  /// claro los conserva el administrador; para rotarlos basta publicar
  /// nuevos hashes en una actualización.
  static const Set<String> _adminCodeHashes = {
    // Código adicional exclusivo de la PWA.
    if (kIsWeb)
      'c0976649578ccbb8e110f2c8d07184e169eff37a91124d7575ff4e1c62981f6e',
    '5f711bde3a4714b16249b960fb977d6c95909a0050fdccf775334b16c4b269af',
    '4c489663954e7ca237b305321b51fbf269a35b0feb3f173d36049fb57225893d',
    '5d6009d828fdd4f22908f256d1d39c91c116c255d7fa7ea158c77f4e9ec96f9f',
    'ae3653749ef365318f8fc464e38fb6f6f128d6a34558065026febb8761449fe6',
    'c6223be1ed7f657440deda79cfcb2815be96324d1a79478ddfbcf731e4e176af',
  };

  static Future<bool> isUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_unlockedKey) ?? false)) return false;
    if (prefs.getString(_methodKey) == 'admin') return true;
    final (_, granted) = await _rollPeriods(prefs, DateTime.now());
    return granted;
  }

  static Future<String?> unlockedMethod() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_methodKey);
  }

  /// Saldo actual de la cartera de recompensas guardado en el dispositivo.
  static Future<int> readRewardBalance() async {
    final prefs = await SharedPreferences.getInstance();
    return _readBalance(prefs);
  }

  /// Estado detallado para la pantalla de recompensas (puede avanzar el
  /// periodo si ha caducado y se ganaron los puntos del periodo anterior).
  static Future<RewardAccessStatus> rewardStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final balance = _readBalance(prefs);
    final method = prefs.getString(_methodKey);
    final unlocked = prefs.getBool(_unlockedKey) ?? false;
    final now = DateTime.now();

    final (periodStart, granted) = await _rollPeriods(prefs, now);
    if (periodStart == null) {
      return RewardAccessStatus(
        totalBalance: balance,
        earnedInCurrentPeriod: balance,
        periodStart: null,
        periodEnd: null,
        isActive: unlocked && method == 'admin',
      );
    }
    final earned = await _earnedPointsBetween(
      prefs,
      periodStart,
      periodStart.add(_periodDuration),
    );
    return RewardAccessStatus(
      totalBalance: balance,
      earnedInCurrentPeriod: earned,
      periodStart: periodStart,
      periodEnd: periodStart.add(_periodDuration),
      isActive: unlocked && (method == 'admin' || granted),
    );
  }

  /// Código de acceso ganado, único por instalación (se muestra en la
  /// pantalla de recompensas solo al alcanzar el saldo requerido).
  static Future<String> earnedCode() async {
    final prefs = await SharedPreferences.getInstance();
    var installId = prefs.getString(_installIdKey);
    if (installId == null || installId.isEmpty) {
      final random = Random.secure();
      installId = List<int>.generate(
        16,
        (_) => random.nextInt(256),
      ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      await prefs.setString(_installIdKey, installId);
    }
    return deriveEarnedCode(installId);
  }

  static String deriveEarnedCode(String installId) {
    final digest = sha256.convert(
      utf8.encode('$_earnedCodeSecret::$installId'),
    );
    final chars = [
      for (var i = 0; i < 8; i++) _alphabet[digest.bytes[i] % 32],
    ];
    return '${chars.sublist(0, 4).join()}-${chars.sublist(4).join()}';
  }

  /// Intenta desbloquear con el código introducido. Devuelve true si el
  /// código es válido (de administrador, o el ganado con saldo suficiente
  /// en el periodo actual).
  static Future<bool> unlock(String input) async {
    final normalized = normalizeCode(input);
    if (normalized.isEmpty) return false;

    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();

    final hash = sha256.convert(utf8.encode(normalized)).toString();
    if (_adminCodeHashes.contains(hash)) {
      return _saveUnlocked(prefs, method: 'admin', now: now, granted: true);
    }

    if (normalized != normalizeCode(await earnedCode())) return false;

    final existingStart = prefs.getInt(_periodStartKey);
    if (existingStart == null) {
      // Primer desbloqueo: manda el saldo histórico acumulado.
      if (_readBalance(prefs) < requiredRewardPoints) return false;
      return _saveUnlocked(
        prefs,
        method: 'reward',
        now: now,
        granted: true,
      );
    }

    // Renovación: tras rodar periodos caducados, el acceso está activo si
    // el periodo anterior ganó los puntos (granted) o si el periodo actual
    // ya los ha ganado.
    final (periodStart, granted) = await _rollPeriods(prefs, now);
    if (granted) {
      return _saveUnlocked(
        prefs,
        method: 'reward',
        now: now,
        granted: true,
        periodStartOverride: periodStart,
      );
    }
    final earnedNow = await _earnedPointsBetween(
      prefs,
      periodStart!,
      periodStart.add(_periodDuration),
    );
    if (earnedNow < requiredRewardPoints) return false;
    return _saveUnlocked(
      prefs,
      method: 'reward',
      now: now,
      granted: true,
      periodStartOverride: periodStart,
    );
  }

  static String normalizeCode(String input) =>
      input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static Future<bool> _saveUnlocked(
    SharedPreferences prefs, {
    required String method,
    required DateTime now,
    required bool granted,
    DateTime? periodStartOverride,
  }) async {
    await prefs.setBool(_unlockedKey, true);
    await prefs.setString(_methodKey, method);
    await prefs.setBool(_periodGrantedKey, granted);
    await prefs.setInt(
      _periodStartKey,
      (periodStartOverride ?? now).millisecondsSinceEpoch,
    );
    return true;
  }

  /// Avanza las ventanas de 30 días ya caducadas. Una ventana da acceso a
  /// la siguiente si en ella se ganaron [requiredRewardPoints].
  /// Devuelve (inicio del periodo actual, acceso concedido en él).
  static Future<(DateTime?, bool)> _rollPeriods(
    SharedPreferences prefs,
    DateTime now,
  ) async {
    final startMs = prefs.getInt(_periodStartKey);
    if (startMs == null) return (null, false);
    var start = DateTime.fromMillisecondsSinceEpoch(startMs);
    var granted = prefs.getBool(_periodGrantedKey) ?? false;
    var changed = false;
    while (!now.isBefore(start.add(_periodDuration))) {
      final earned = await _earnedPointsBetween(
        prefs,
        start,
        start.add(_periodDuration),
      );
      granted = earned >= requiredRewardPoints;
      start = start.add(_periodDuration);
      changed = true;
    }
    if (changed) {
      await prefs.setInt(_periodStartKey, start.millisecondsSinceEpoch);
      await prefs.setBool(_periodGrantedKey, granted);
    }
    return (start, granted);
  }

  static int _readBalance(SharedPreferences prefs) {
    final raw = prefs.getString(_walletKey);
    if (raw == null || raw.isEmpty) return 0;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return (decoded['balance'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<int> _earnedPointsBetween(
    SharedPreferences prefs,
    DateTime start,
    DateTime end,
  ) async {
    final raw = prefs.getString(_walletKey);
    if (raw == null || raw.isEmpty) return 0;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final history = (decoded['history'] as List?) ?? const [];
      var total = 0;
      for (final entry in history.whereType<Map>()) {
        final map = Map<String, dynamic>.from(entry);
        final date = DateTime.tryParse(map['date']?.toString() ?? '');
        if (date == null) continue;
        if (!date.isBefore(start) && date.isBefore(end)) {
          total += (map['points'] as num?)?.toInt() ?? 0;
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }
}
