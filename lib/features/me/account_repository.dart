import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';

/// 账号设置类接口（改密 / 健康检查）。
class AccountRepository {
  AccountRepository(this._dio);

  final Dio _dio;

  Future<void> changePassword(String oldPassword, String newPassword) async {
    await _dio.post(
      '/api/auth/password',
      data: {'old': oldPassword, 'new': newPassword},
    );
  }

  /// 健康检查（公开端点，用于关于页探测后端连通性）。
  Future<bool> healthy() async {
    try {
      final r = await _dio.get('/api/health');
      return asMap(r.data)['ok'] == true;
    } catch (_) {
      return false;
    }
  }
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(ref.watch(dioProvider)),
);
