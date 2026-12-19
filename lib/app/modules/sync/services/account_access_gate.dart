import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Puerta de acceso al login/registro de la app.
///
/// La pantalla de cuenta está desactivada por defecto. Se activa
/// introduciendo un código de acceso, que se puede obtener de dos formas:
///
/// 1. Ganándolo: al alcanzar [requiredRewardPoints] en la cartera de
///    recompensas (10 puntos por vídeo recompensado → 5 vídeos) la app
///    muestra un código único para este dispositivo.
/// 2. Con un código facilitado por el administrador: solo se guardan los
///    hashes SHA-256 de los códigos válidos, nunca los códigos en claro.
///
/// OJO: es una barrera de producto (monetización/adopción), no de seguridad:
/// el registro de Supabase sigue existiendo en el servidor (con sus RLS) y
/// un cliente modificado podría saltarse esta puerta. Sirve para que el
/// flujo normal de la app solo ofrezca cuentas a quien lo haya ganado.
abstract final class AccountAccessGate {
  /// Puntos de recompensa necesarios para obtener el código de acceso.
  /// Cada vídeo recompensado da 10 puntos: 50 puntos = 5 vídeos.
  /// Ajustable tras observar conversión/abandono.
  static const int requiredRewardPoints = 50;

  static const int rewardPointsPerVideo = 10;

  static const _unlockedKey = 'account_access_unlocked_v1';
  static const _methodKey = 'account_access_method_v1';
  static const _installIdKey = 'account_access_install_id_v1';
  static const _walletKey = 'calendario_reward_wallet_v1';

  // Secreto (solo ofuscación) para derivar el código ganado por dispositivo.
  static const _earnedCodeSecret = 'calendario-access-v1';

  static const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Hashes SHA-256 de los códigos de administrador válidos
  /// (formato AJAT-XXXX-XXXX, normalizados sin guiones). Los códigos en
  /// claro los conserva el administrador; para rotarlos basta publicar
  /// nuevos hashes en una actualización.
  static const Set<String> _adminCodeHashes = {
    '5f711bde3a4714b16249b960fb977d6c95909a0050fdccf775334b16c4b269af',
    '4c489663954e7ca237b305321b51fbf269a35b0feb3f173d36049fb57225893d',
    '5d6009d828fdd4f22908f256d1d39c91c116c255d7fa7ea158c77f4e9ec96f9f',
    'ae3653749ef365318f8fc464e38fb6f6f128d6a34558065026febb8761449fe6',
    'c6223be1ed7f657440deda79cfcb2815be96324d1a79478ddfbcf731e4e176af',
  };

  static Future<bool> isUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_unlockedKey) ?? false;
  }

  static Future<String?> unlockedMethod() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_methodKey);
  }

  /// Saldo actual de la cartera de recompensas guardado en el dispositivo.
  static Future<int> readRewardBalance() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_walletKey);
    if (raw == null || raw.isEmpty) return 0;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return (decoded['balance'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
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
  /// código es válido (de administrador, o el ganado con saldo suficiente).
  static Future<bool> unlock(String input) async {
    final normalized = normalizeCode(input);
    if (normalized.isEmpty) return false;

    final hash = sha256.convert(utf8.encode(normalized)).toString();
    if (_adminCodeHashes.contains(hash)) {
      return _saveUnlocked('admin');
    }

    final balance = await readRewardBalance();
    if (balance >= requiredRewardPoints &&
        normalized == normalizeCode(await earnedCode())) {
      return _saveUnlocked('reward');
    }
    return false;
  }

  static String normalizeCode(String input) =>
      input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static Future<bool> _saveUnlocked(String method) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_unlockedKey, true);
    await prefs.setString(_methodKey, method);
    return true;
  }
}
