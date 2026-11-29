import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../class/class_providers.dart';
import 'models.dart';

class SettingsRepository {
  SettingsRepository(this._dio);

  final Dio _dio;

  /// 改名/改年级（grade 按名称 find-or-create）。
  Future<void> renameClass(
    int classId, {
    String? name,
    String? grade,
  }) async {
    await _dio.put(
      '/api/classes/$classId',
      data: {'name': ?name, 'grade': ?grade},
    );
  }

  Future<void> setSubjects(int classId, List<String> subjects) async {
    await _dio.put(
      '/api/classes/$classId/subjects',
      data: {'subjects': subjects},
    );
  }

  /// 设/清一体机学生密码（null=清除；改密会踢掉该班全部学生会话）。
  Future<void> setStudentPass(int classId, String? password) async {
    await _dio.put(
      '/api/classes/$classId/student-pass',
      data: {'password': password},
    );
  }

  Future<void> saveQuickPhrases(int classId, List<String> phrases) async {
    await _dio.put(
      '/api/classes/$classId/quick-phrases',
      data: {'phrases': phrases},
    );
  }

  Future<QuoteConfig> quoteConfig(int classId) async {
    final r = await _dio.get('/api/classes/$classId/quote-config');
    return QuoteConfig.fromJson(asMap(r.data)['config'] as Map<String, dynamic>);
  }

  Future<void> saveQuoteConfig(int classId, QuoteConfig config) async {
    await _dio.put(
      '/api/classes/$classId/quote-config',
      data: config.toJson(),
    );
  }

  /// 生成家长视图链接 key（顺带返回班级码）。
  Future<ParentLink> createParentLink(int classId) async {
    final r = await _dio.post('/api/classes/$classId/parent-link');
    return ParentLink.fromJson(asMap(r.data));
  }

  Future<String> resetClassCode(int classId) async {
    final r = await _dio.post('/api/classes/$classId/class-code');
    return asMap(r.data)['code'] as String;
  }

  /// 备份班级全量 JSON 到临时文件并拉起系统分享。
  Future<File> backup(int classId, String className) async {
    final r = await _dio.get('/api/classes/$classId/backup');
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/班级备份_${className}_备份.json');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(r.data),
    );
    return file;
  }

  Future<void> shareBackup(int classId, String className) async {
    final file = await backup(classId, className);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'application/json')]),
    );
  }

  /// 恢复备份（服务端校验 class.id 一致，不可撤销）。
  Future<void> restore(int classId, String backupJson) async {
    await _dio.put(
      '/api/classes/$classId/restore',
      data: backupJson,
      options: Options(headers: {'Content-Type': 'application/json'}),
    );
  }

  Future<List<AuditLog>> audit(int classId, {int limit = 200}) async {
    final r = await _dio.get(
      '/api/classes/$classId/audit',
      queryParameters: {'limit': limit},
    );
    return (asMap(r.data)['logs'] as List<dynamic>? ?? const [])
        .map((e) => AuditLog.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(ref.watch(dioProvider)),
);

final quoteConfigProvider =
    FutureProvider.autoDispose<QuoteConfig>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(settingsRepositoryProvider).quoteConfig(cls.id);
});

final auditLogsProvider = FutureProvider.autoDispose<List<AuditLog>>((ref) {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(settingsRepositoryProvider).audit(cls.id);
});
