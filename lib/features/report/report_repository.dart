import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import 'models.dart';

class ReportRepository {
  ReportRepository(this._dio);

  final Dio _dio;

  Future<ClassReport> collect(int classId, String from, String to) async {
    final r = await _dio.get(
      '/api/classes/$classId/report',
      queryParameters: {'from': from, 'to': to},
    );
    return ClassReport.fromJson(asMap(r.data));
  }

  Future<ReportSummary?> summary(int classId, String from, String to) async {
    final r = await _dio.get(
      '/api/classes/$classId/report/summary',
      queryParameters: {'from': from, 'to': to},
    );
    final data = asMap(r.data);
    if (data['text'] == null) return null;
    return ReportSummary.fromJson(data);
  }

  /// AI 生成周总结（家长群文案）。AI 未配置时 503。
  Future<ReportSummary> generateSummary(
    int classId, {
    required String from,
    required String to,
    bool force = false,
  }) async {
    final r = await _dio.post(
      '/api/classes/$classId/report/summary',
      data: {'from': from, 'to': to, 'force': force},
    );
    return ReportSummary.fromJson(asMap(r.data));
  }
}

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => ReportRepository(ref.watch(dioProvider)),
);
