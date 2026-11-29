import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../class/class_providers.dart';
import 'models.dart';

class LeavesRepository {
  LeavesRepository(this._dio);

  final Dio _dio;

  Future<List<Leave>> list(int classId) async {
    final r = await _dio.get('/api/classes/$classId/leaves');
    return (asMap(r.data)['leaves'] as List<dynamic>? ?? const [])
        .map((e) => Leave.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// 教师登记：服务端直接置为 approved 并展开考勤格。
  Future<int> create(
    int classId, {
    required int studentId,
    required String fromDay,
    required String toDay,
    String? reason,
  }) async {
    final r = await _dio.post(
      '/api/classes/$classId/leaves',
      data: {
        'student_id': studentId,
        'from_day': fromDay,
        'to_day': toDay,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      },
    );
    return (asMap(r.data)['id'] as num).toInt();
  }

  Future<void> decide(int classId, int leaveId, {required bool approve}) async {
    await _dio.post(
      '/api/classes/$classId/leaves/$leaveId/decision',
      data: {'approve': approve},
    );
  }

  Future<void> delete(int classId, int leaveId) =>
      _dio.delete('/api/classes/$classId/leaves/$leaveId');
}

final leavesRepositoryProvider = Provider<LeavesRepository>(
  (ref) => LeavesRepository(ref.watch(dioProvider)),
);

final leavesProvider = FutureProvider.autoDispose<List<Leave>>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(leavesRepositoryProvider).list(cls.id);
});
