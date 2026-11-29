import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../class/models.dart';

/// 学生管理接口：增删改/批量导入/学号/身份证尾。
class StudentsRepository {
  StudentsRepository(this._dio);

  final Dio _dio;

  Future<StudentBrief> add(int classId, String name) async {
    final r = await _dio.post(
      '/api/classes/$classId/students',
      data: {'name': name},
    );
    return StudentBrief.fromJson(asMap(r.data)['student'] as Map<String, dynamic>);
  }

  /// 批量导入（同名自动跳过）。返回 added 数。
  Future<(int, List<String>)> bulkAdd(
    int classId,
    List<String> names,
  ) async {
    final r = await _dio.post(
      '/api/classes/$classId/students/bulk',
      data: {
        'students': [for (final n in names) {'name': n}],
      },
    );
    final data = asMap(r.data);
    return (
      (data['added'] as num? ?? 0).toInt(),
      (data['skipped'] as List<dynamic>? ?? const []).cast<String>(),
    );
  }

  Future<void> update(
    int classId,
    int studentId, {
    String? name,
    bool? active,
    String? studentNo,
  }) async {
    await _dio.put(
      '/api/classes/$classId/students/$studentId',
      data: {
        'name': ?name,
        'active': ?active,
        'student_no': ?studentNo,
      },
    );
  }

  Future<void> setIdTail(int classId, int studentId, String? tail) async {
    await _dio.post(
      '/api/classes/$classId/students/$studentId/id-tail',
      data: {'tail': tail},
    );
  }

  /// 解绑家长（撤销其全部家长令牌）。
  Future<void> unbindParents(int classId, int studentId) async {
    await _dio.post('/api/classes/$classId/students/$studentId/unbind');
  }
}

final studentsRepositoryProvider = Provider<StudentsRepository>(
  (ref) => StudentsRepository(ref.watch(dioProvider)),
);
