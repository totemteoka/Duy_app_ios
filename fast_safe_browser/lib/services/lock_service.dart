import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Khóa app bằng mẫu hình. Mẫu được lưu dạng băm (SHA-256 + salt)
/// trong Keychain / Keystore, không lưu mẫu gốc.
class LockService extends ChangeNotifier {
  static const _kHash = 'pattern_hash';
  static const _kSalt = 'pattern_salt';
  static const _kBiometric = 'biometric_unlock';

  final _storage = const FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  final _auth = LocalAuthentication();

  String? _hash;
  String? _salt;
  bool biometricEnabled = false;
  bool biometricAvailable = false;

  /// Máy có Face ID / Touch ID / mật mã máy để xác thực (dùng cho khóa tab riêng tư).
  bool deviceAuthAvailable = false;

  /// App đang bị khóa, cần vẽ mẫu để mở.
  bool locked = false;

  bool get enabled => _hash != null;

  Future<void> load() async {
    try {
      _hash = await _storage.read(key: _kHash);
      _salt = await _storage.read(key: _kSalt);
      biometricEnabled = (await _storage.read(key: _kBiometric)) == '1';
    } catch (_) {
      _hash = null;
    }
    try {
      biometricAvailable =
          await _auth.canCheckBiometrics && await _auth.isDeviceSupported();
    } catch (_) {
      biometricAvailable = false;
    }
    try {
      deviceAuthAvailable = await _auth.isDeviceSupported();
    } catch (_) {
      deviceAuthAvailable = false;
    }
    locked = enabled;
  }

  String _digest(List<int> pattern, String salt) =>
      sha256.convert(utf8.encode('$salt:${pattern.join('-')}')).toString();

  Future<void> setPattern(List<int> pattern) async {
    final rnd = Random.secure();
    _salt = base64Url.encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    _hash = _digest(pattern, _salt!);
    await _storage.write(key: _kSalt, value: _salt);
    await _storage.write(key: _kHash, value: _hash);
    locked = false;
    notifyListeners();
  }

  Future<void> disable() async {
    _hash = null;
    _salt = null;
    biometricEnabled = false;
    await _storage.delete(key: _kHash);
    await _storage.delete(key: _kSalt);
    await _storage.delete(key: _kBiometric);
    locked = false;
    notifyListeners();
  }

  bool verify(List<int> pattern) =>
      _hash != null && _salt != null && _digest(pattern, _salt!) == _hash;

  bool tryUnlock(List<int> pattern) {
    if (!verify(pattern)) return false;
    locked = false;
    notifyListeners();
    return true;
  }

  Future<bool> tryBiometricUnlock() async {
    if (!biometricEnabled || !biometricAvailable) return false;
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Unlock Safe Browser',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (ok) {
        locked = false;
        notifyListeners();
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// Xác thực bằng Face ID / Touch ID hoặc mật mã máy. Không đổi trạng thái khóa app.
  Future<bool> authenticate(String reason) async {
    if (!deviceAuthAvailable) return false;
    _suspend++;
    try {
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    } finally {
      Future.delayed(const Duration(milliseconds: 800), () => _suspend--);
    }
  }

  Future<void> setBiometric(bool v) async {
    biometricEnabled = v;
    await _storage.write(key: _kBiometric, value: v ? '1' : '0');
    notifyListeners();
  }

  int _suspend = 0;

  /// Chạy một thao tác mở màn hình hệ thống (chọn file, chia sẻ...) mà không
  /// bị khóa lại khi quay về.
  Future<T> withoutAutoLock<T>(Future<T> Function() action) async {
    _suspend++;
    try {
      return await action();
    } finally {
      Future.delayed(const Duration(milliseconds: 800), () => _suspend--);
    }
  }

  /// Gọi khi app ra nền: lần quay lại sẽ phải mở khóa lại.
  void lockNow() {
    if (_suspend > 0) return;
    if (enabled && !locked) {
      locked = true;
      notifyListeners();
    }
  }
}
