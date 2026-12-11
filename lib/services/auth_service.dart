import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import 'crypto_service.dart';

enum VaultMode { real, decoy }

class UnlockResult {
  final VaultMode? mode;
  final Uint8List? key;
  final Duration? lockedFor;

  /// True when a credential was actually checked and was wrong.
  final bool wrong;

  const UnlockResult({this.mode, this.key, this.lockedFor, this.wrong = false});
  bool get ok => mode != null && key != null;
}

/// PIN/password setup + verification, per-vault master keys and biometrics.
/// Everything sensitive lives in Android Keystore / iOS Keychain.
class AuthService {
  static const _store = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  final LocalAuthentication _bio = LocalAuthentication();

  String _k(String name, VaultMode m) => '${name}_${m.name}';

  Future<bool> isSetup() async =>
      (await _store.read(key: _k('hash', VaultMode.real))) != null;

  /// First-time setup: creates both vaults. [decoy] opens an empty fake vault.
  Future<void> setup({required String real, required String decoy}) async {
    await _saveCredential(VaultMode.real, real, newKey: true);
    await _saveCredential(VaultMode.decoy, decoy, newKey: true);
  }

  /// Changes both credentials but keeps the existing keys (data stays readable).
  Future<void> changeCredentials({
    required String real,
    required String decoy,
  }) async {
    await _saveCredential(VaultMode.real, real, newKey: false);
    await _saveCredential(VaultMode.decoy, decoy, newKey: false);
  }

  Future<void> _saveCredential(
    VaultMode m,
    String credential, {
    required bool newKey,
  }) async {
    final salt = CryptoService.randomBytes(16);
    final hash = await CryptoService.hashPin(credential, salt);
    await _store.write(key: _k('salt', m), value: base64Encode(salt));
    await _store.write(key: _k('hash', m), value: base64Encode(hash));
    if (newKey) {
      await _store.write(
        key: _k('key', m),
        value: base64Encode(CryptoService.randomBytes(32)),
      );
    }
  }

  Future<Uint8List> _key(VaultMode m) async =>
      base64Decode((await _store.read(key: _k('key', m)))!);

  /// Used to store intruder selfies encrypted with the real vault's key.
  Future<Uint8List> realKey() => _key(VaultMode.real);

  Future<UnlockResult> unlockWith(String credential) async {
    final until = await _lockedUntil();
    if (until != null && until.isAfter(DateTime.now())) {
      return UnlockResult(lockedFor: until.difference(DateTime.now()));
    }
    for (final m in VaultMode.values) {
      final salt = base64Decode((await _store.read(key: _k('salt', m)))!);
      final stored = base64Decode((await _store.read(key: _k('hash', m)))!);
      final given = await CryptoService.hashPin(credential, salt);
      if (CryptoService.equals(stored, given)) {
        await _store.write(key: 'fails', value: '0');
        return UnlockResult(mode: m, key: await _key(m));
      }
    }
    return UnlockResult(lockedFor: await _registerFailure(), wrong: true);
  }

  /// Biometric unlock opens the real vault only.
  Future<UnlockResult> unlockWithBiometrics() async {
    try {
      final available =
          await _bio.canCheckBiometrics && await _bio.isDeviceSupported();
      if (!available) return const UnlockResult();
      final ok = await _bio.authenticate(
        localizedReason: 'Vault kholne ke liye verify karein',
        options: const AuthenticationOptions(biometricOnly: true),
      );
      if (!ok) return const UnlockResult();
      return UnlockResult(
        mode: VaultMode.real,
        key: await _key(VaultMode.real),
      );
    } catch (_) {
      return const UnlockResult();
    }
  }

  // Lockout: after 5 wrong tries, wait 30s * 2^(n-5), max 1 hour.
  Future<DateTime?> _lockedUntil() async {
    final v = await _store.read(key: 'lock_until');
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(int.parse(v));
  }

  Future<Duration?> _registerFailure() async {
    final n = int.parse(await _store.read(key: 'fails') ?? '0') + 1;
    await _store.write(key: 'fails', value: '$n');
    if (n < 5) return null;
    final shift = (n - 5).clamp(0, 7).toInt();
    final secs = (30 * (1 << shift)).clamp(30, 3600).toInt();
    final until = DateTime.now().add(Duration(seconds: secs));
    await _store.write(
      key: 'lock_until',
      value: '${until.millisecondsSinceEpoch}',
    );
    return Duration(seconds: secs);
  }
}
