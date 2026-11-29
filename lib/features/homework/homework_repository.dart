import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import 'models.dart';

class HomeworkRepository {
  HomeworkRepository(this._dio);

  final Dio _dio;

  Future<List<HwRecord>> records(int classId, String from, String to) async {
    final r = await _dio.get(
      '/api/classes/$classId/hw-records',
      queryParameters: {'from': from, 'to': to},
    );
    return (asMap(r.data)['records'] as List<dynamic>? ?? const [])
        .map((e) => HwRecord.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((rec) => !rec.deleted)
        .toList();
  }

  /// 布置/清空一科作业。`content` 空串 = 清空该科。
  Future<void> putTask(
    int classId, {
    required String day,
    required String subject,
    required String content,
  }) async {
    await _dio.put(
      '/api/classes/$classId/hw-tasks',
      data: {'day': day, 'subject': subject, 'content': content},
    );
  }

  /// 全量替换某个 (day, subject, item_no) 的未交名单。
  Future<void> putRecord(
    int classId, {
    required String day,
    required String subject,
    required int itemNo,
    required List<int> missing,
  }) async {
    await _dio.put(
      '/api/classes/$classId/hw-records',
      data: {
        'day': day,
        'subject': subject,
        'item_no': itemNo,
        'missing': missing,
      },
    );
  }

  Future<void> deleteRecord(
    int classId, {
    required String day,
    required String subject,
    required int itemNo,
  }) async {
    await _dio.delete(
      '/api/classes/$classId/hw-records',
      queryParameters: {'day': day, 'subject': subject, 'item_no': itemNo},
    );
  }
}

final homeworkRepositoryProvider = Provider<HomeworkRepository>(
  (ref) => HomeworkRepository(ref.watch(dioProvider)),
);
