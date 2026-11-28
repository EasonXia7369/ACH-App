import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import '../constants.dart';
import '../storage/token_store.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => TokenStore());

/// 全局 HTTP 客户端：自动带令牌与设备标识，401 时强制登出。
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: kApiBase,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 25),
      headers: {'Accept': 'application/json'},
    ),
  );
  final store = ref.watch(tokenStoreProvider);

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await store.token();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        options.headers['X-Push-Device'] = await store.deviceId();
        handler.next(options);
      },
    ),
  );
  dio.interceptors.add(_SessionInterceptor(ref));
  return dio;
});

/// 会话失效处理：任意业务请求 401（登录/激活端点除外）即销毁本地会话。
class _SessionInterceptor extends Interceptor {
  _SessionInterceptor(this._ref);

  final Ref _ref;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final path = err.requestOptions.path;
    if (err.response?.statusCode == 401 &&
        !path.contains('/auth/login') &&
        !path.contains('/auth/activate')) {
      await _ref.read(tokenStoreProvider).clear();
      _ref.read(authControllerProvider.notifier).forceLogout();
    }
    handler.next(err);
  }
}

/// 提取服务端统一错误消息（`{ error: '中文消息' }`）为可展示文案。
String serverError(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) {
      return data['error'] as String;
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return '网络连接失败，请检查网络后重试';
      default:
        return '请求失败（${error.response?.statusCode ?? error.type.name}）';
    }
  }
  return '请求失败';
}
