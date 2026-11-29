// 应用内更新服务：检查版本清单 → 下载 APK（进度回调）→ 拉起系统安装器。

import 'package:dio/dio.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';

class LatestInfo {
  const LatestInfo({
    required this.version,
    required this.code,
    required this.notes,
    required this.apkUrl,
    this.sha256,
    this.publishedAt,
  });

  final String version;
  final int code;
  final String notes;
  final String apkUrl;
  final String? sha256;
  final String? publishedAt;

  factory LatestInfo.fromJson(Map<String, dynamic> json) => LatestInfo(
        version: json['version'] as String,
        code: (json['code'] as num).toInt(),
        notes: json['notes'] as String? ?? '',
        apkUrl: json['apk_url'] as String,
        sha256: json['sha256'] as String?,
        publishedAt: json['published_at'] as String?,
      );
}

class UpdateRepository {
  UpdateRepository(this._dio);

  final Dio _dio;

  Future<LatestInfo?> latest() async {
    final r = await _dio.get('/api/app/latest');
    return LatestInfo.fromJson(asMap(r.data));
  }

  /// 下载 APK 到应用缓存目录，[onProgress] 回调 0~1。返回本地文件路径。
  Future<String> download(
    LatestInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final savePath = '${dir.path}/ark-update-${info.version}.apk';
    // info.apkUrl 是完整代理地址（Worker 按白名单校验后流式转发）
    await _dio.download(
      info.apkUrl,
      savePath,
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress?.call(received / total);
      },
    );
    return savePath;
  }

  /// 拉起系统安装器。返回是否成功跳转。
  Future<bool> install(String path) async {
    final result = await OpenFilex.open(
      path,
      type: 'application/vnd.android.package-archive',
    );
    return result.type == ResultType.done;
  }
}

final updateRepositoryProvider = Provider<UpdateRepository>(
  (ref) => UpdateRepository(ref.watch(dioProvider)),
);

/// 当前安装的版本号（versionName + versionCode）。
final currentVersionProvider = FutureProvider.autoDispose<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
);

/// 远端最新版本信息（拉取失败 = null，静默）。
final latestInfoProvider = FutureProvider.autoDispose<LatestInfo?>(
  (ref) async {
    try {
      return await ref.watch(updateRepositoryProvider).latest();
    } catch (_) {
      return null;
    }
  },
);

/// 是否有可用更新：远端 code > 本地 code。
final hasUpdateProvider = Provider.autoDispose<bool>((ref) {
  final latest = ref.watch(latestInfoProvider).value;
  final current = ref.watch(currentVersionProvider).value;
  if (latest == null || current == null) return false;
  return latest.code > (int.tryParse(current.buildNumber) ?? 0);
});

/// 「跳过此版本」：本地记住不再提示的版本名。
class SkippedVersion extends Notifier<String?> {
  static const _kSkip = 'ark-update-skip';

  @override
  String? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    state = p.getString(_kSkip);
  }

  Future<void> skip(String version) async {
    state = version;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kSkip, version);
  }

  Future<void> clear() async {
    state = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_kSkip);
  }
}

final skippedVersionProvider =
    NotifierProvider<SkippedVersion, String?>(SkippedVersion.new);

/// 是否应显示更新横幅：有更新 && 未被跳过。
final showUpdateBannerProvider = Provider.autoDispose<bool>((ref) {
  if (!ref.watch(hasUpdateProvider)) return false;
  final latest = ref.watch(latestInfoProvider).value;
  final skipped = ref.watch(skippedVersionProvider);
  if (latest == null) return false;
  return skipped != latest.version;
});

/// 下载并拉起安装（供横幅/关于页调用）。
Future<void> downloadAndInstall(
  WidgetRef ref,
  LatestInfo info, {
  void Function(double progress)? onProgress,
}) async {
  final path =
      await ref.read(updateRepositoryProvider).download(info, onProgress: onProgress);
  await ref.read(updateRepositoryProvider).install(path);
}
