import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';

class AuthRepository {
  AuthRepository(this._dio);

  final Dio _dio;

  Future<LoginResult> login(String name, String password) async {
    final r = await _dio.post(
      '/api/auth/login',
      data: {'name': name, 'password': password},
    );
    return LoginResult.fromJson(asMap(r.data));
  }

  Future<MeResult> me() async {
    final r = await _dio.get('/api/auth/me');
    return MeResult.fromJson(asMap(r.data));
  }

  /// 登出失败不抛（令牌本地已删，服务端会话到期自动回收）。
  Future<void> logout() async {
    try {
      await _dio.post('/api/auth/logout');
    } catch (_) {}
  }

  /// 同意协议。版本过期（409 `{ error, current }`）时自动按最新版本重试。
  Future<ConsentInfo> agreeConsent(String version) async {
    try {
      final r = await _dio.post(
        '/api/auth/consent',
        data: {'version': version},
      );
      return ConsentInfo.fromJson(asMap(r.data)['consent'] as Map<String, dynamic>);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (e.response?.statusCode == 409 &&
          data is Map &&
          data['current'] is String) {
        return agreeConsent(data['current'] as String);
      }
      rethrow;
    }
  }
}

Map<String, dynamic> asMap(dynamic data) =>
    Map<String, dynamic>.from(data as Map);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider)),
);
