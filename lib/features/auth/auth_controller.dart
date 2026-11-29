import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/models.dart';
import 'auth_repository.dart';

/// 当前登录态。`null` = 未登录。
class AuthState {
  const AuthState({required this.user, this.consent});

  final ApiUser user;
  final ConsentInfo? consent;

  /// 是否需要弹协议（离线降级态 consent 为 null，不弹）。
  bool get needsConsent {
    final c = consent;
    return c != null && !c.agreed;
  }
}

class AuthController extends AsyncNotifier<AuthState?> {
  @override
  Future<AuthState?> build() async {
    final store = ref.watch(tokenStoreProvider);
    final token = await store.token();
    if (token == null || token.isEmpty) return null;

    try {
      final repo = ref.watch(authRepositoryProvider);
      final me = await repo.me();
      await store.saveSession(token, me.user);
      // 静默续期：换发新令牌顺延 30 天，失败不影响本次登录态。
      try {
        final renewed = await repo.renew();
        await store.saveSession(renewed.token, renewed.user);
      } catch (_) {}
      return AuthState(user: me.user, consent: me.consent);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await store.clear();
        await store.setLoginExpired(true);
        return null;
      }
      // 网络失败但本地有令牌：用缓存的用户快照进入降级态（不阻塞启动）。
      final cached = await store.user();
      if (cached != null) {
        return AuthState(user: cached);
      }
      rethrow;
    }
  }

  /// 登录。失败抛异常（通常是 [DioException]），由界面展示 [serverError]。
  Future<void> login(String name, String password) async {
    final r = await ref.read(authRepositoryProvider).login(name, password);
    await ref.read(tokenStoreProvider).saveSession(r.token, r.user);
    await ref.read(tokenStoreProvider).setLastName(name);
    await ref.read(tokenStoreProvider).setLoginExpired(false);
    state = AsyncData(AuthState(user: r.user, consent: r.consent));
  }

  /// 邀请码激活并登录。
  Future<void> activate(String code, String name, String password) async {
    final r =
        await ref.read(authRepositoryProvider).activate(code, name, password);
    await ref.read(tokenStoreProvider).saveSession(r.token, r.user);
    await ref.read(tokenStoreProvider).setLastName(name);
    await ref.read(tokenStoreProvider).setLoginExpired(false);
    state = AsyncData(AuthState(user: r.user, consent: r.consent));
  }

  /// 同意协议并更新本地状态。
  Future<void> agreeConsent() async {
    final current = state.value;
    if (current == null) return;
    final version = current.consent?.version;
    if (version == null || version.isEmpty) return;
    final consent =
        await ref.read(authRepositoryProvider).agreeConsent(version);
    state = AsyncData(AuthState(user: current.user, consent: consent));
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    await ref.read(tokenStoreProvider).clear();
    state = const AsyncData(null);
  }

  /// 401 拦截器触发：存储已清，只复位内存态。
  void forceLogout() {
    state = const AsyncData(null);
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthState?>(AuthController.new);
