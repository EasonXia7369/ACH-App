import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';

/// AI 配置（仅管理员）。baseUrl 留空 = 清除自配，回退 Workers AI。
class AiConfig {
  const AiConfig({
    required this.enabled,
    required this.source,
    required this.workersAiAvailable,
    this.hasKey = false,
    this.keyMask = '',
    this.baseUrl = '',
    this.model = '',
  });

  final bool enabled;
  final String source;
  final bool workersAiAvailable;
  final bool hasKey;
  final String keyMask;
  final String baseUrl;
  final String model;

  factory AiConfig.fromJson(Map<String, dynamic> json) => AiConfig(
        enabled: jsonBool(json['enabled']) ?? false,
        source: json['source'] as String? ?? '',
        workersAiAvailable: jsonBool(json['workersAiAvailable']) ?? false,
        hasKey: jsonBool((json['custom'] as Map?)?['hasKey']) ?? false,
        keyMask:
            ((json['custom'] as Map?)?['keyMask'] as String?) ?? '',
        baseUrl: ((json['custom'] as Map?)?['baseUrl'] as String?) ?? '',
        model: ((json['custom'] as Map?)?['model'] as String?) ?? '',
      );
}

class AiSettingsRepository {
  AiSettingsRepository(this._dio);

  final Dio _dio;

  Future<AiConfig> get() async {
    final r = await _dio.get('/api/ai/config');
    return AiConfig.fromJson(asMap(r.data));
  }

  /// 保存自配（apiKey 留空不改；baseUrl 留空=清除）。
  Future<void> save({
    String? apiKey,
    String? baseUrl,
    String? model,
  }) async {
    await _dio.put(
      '/api/ai/config',
      data: {'apiKey': ?apiKey, 'baseUrl': baseUrl, 'model': model},
    );
  }

  /// 连通性测试。返回 (ok, sample|error)。
  Future<(bool, String)> test({
    String? apiKey,
    required String baseUrl,
    String? model,
  }) async {
    final r = await _dio.post(
      '/api/ai/config/test',
      data: {
        'apiKey': ?apiKey,
        'baseUrl': baseUrl,
        'model': ?model,
      },
    );
    final data = asMap(r.data);
    return (
      jsonBool(data['ok']) ?? false,
      '${data['ok'] == true ? data['sample'] : data['error']}',
    );
  }
}

final aiSettingsRepositoryProvider = Provider<AiSettingsRepository>(
  (ref) => AiSettingsRepository(ref.watch(dioProvider)),
);
