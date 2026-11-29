import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';

/// 本地持久化：登录令牌、用户快照、设备标识。
///
/// 与 Web 端 localStorage key 保持同名（`ark-token` 等），便于排查。
class TokenStore {
  static const _kToken = 'ark-token';
  static const _kUser = 'ark-user';
  static const _kDevice = 'ark-device';
  static const _kLastName = 'ark-last-name';
  static const _kExpired = 'ark-login-expired';

  SharedPreferences? _prefs;

  Future<SharedPreferences> _p() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<String?> token() async => (await _p()).getString(_kToken);

  Future<ApiUser?> user() async {
    final raw = (await _p()).getString(_kUser);
    if (raw == null) return null;
    try {
      return ApiUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(String token, ApiUser user) async {
    final p = await _p();
    await p.setString(_kToken, token);
    await p.setString(_kUser, jsonEncode(user.toJson()));
  }

  Future<void> clear() async {
    final p = await _p();
    await p.remove(_kToken);
    await p.remove(_kUser);
  }

  /// 上次成功登录的姓名（重新登录时预填）。
  Future<String?> lastName() async => (await _p()).getString(_kLastName);

  Future<void> setLastName(String name) async =>
      (await _p()).setString(_kLastName, name);

  /// 令牌被服务端判定过期时置位，登录页据此提示「登录已过期」。
  Future<bool> loginExpired() async =>
      (await _p()).getBool(_kExpired) ?? false;

  Future<void> setLoginExpired(bool v) async =>
      (await _p()).setBool(_kExpired, v);

  /// 持久设备标识（随每次请求放在 `X-Push-Device` 头，服务端用于推送去重）。
  Future<String> deviceId() async {
    final p = await _p();
    var id = p.getString(_kDevice);
    if (id == null || id.isEmpty) {
      final r = Random.secure();
      id = List.generate(
        16,
        (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      await p.setString(_kDevice, id);
    }
    return id;
  }
}
