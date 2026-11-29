import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/utils/dates.dart';
import '../class/class_providers.dart';
import '../class/models.dart';
import 'models.dart';

class AttendanceRepository {
  AttendanceRepository(this._dio);

  final Dio _dio;

  Future<List<AttendanceRecord>> day(int classId, String day) =>
      refDay(classId, day);

  Future<List<AttendanceRecord>> refDay(int classId, String day) async {
    final r = await _dio.get(
      '/api/classes/$classId/attendance',
      queryParameters: {'day': day},
    );
    return (asMap(r.data)['records'] as List<dynamic>? ?? const [])
        .map(
          (e) => AttendanceRecord.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  /// 批量写单日考勤；status='present' 的条目会被服务端删除（出勤不落盘）。
  Future<void> save(int classId, String day, List<AttendanceEntry> entries) async {
    await _dio.put(
      '/api/classes/$classId/attendance',
      data: {
        'day': day,
        'entries': [
          for (final e in entries)
            {
              'student_id': e.studentId,
              'slot': e.slot,
              'status': e.status,
              if (e.note != null && e.note!.isNotEmpty) 'note': e.note,
            },
        ],
      },
    );
  }

  Future<AttendanceStats> stats(
    int classId, {
    required String month,
    required String mode,
  }) async {
    final r = await _dio.get(
      '/api/classes/$classId/attendance/stats',
      queryParameters: {'month': month, 'mode': mode},
    );
    return AttendanceStats.fromJson(asMap(r.data));
  }
}

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => AttendanceRepository(ref.watch(dioProvider)),
);

/// 单日考勤记录（仅异常格）。
final attendanceDayProvider =
    FutureProvider.autoDispose.family<List<AttendanceRecord>, String>(
  (ref, day) async {
    final cls = ref.watch(currentClassProvider);
    if (cls == null) throw StateError('NO_CLASS');
    return ref.watch(attendanceRepositoryProvider).refDay(cls.id, day);
  },
);

/// 月度统计（mode: day/time）。月份取当前月。
final attendanceStatsProvider =
    FutureProvider.autoDispose.family<AttendanceStats, String>((ref, mode) {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref
      .watch(attendanceRepositoryProvider)
      .stats(cls.id, month: monthString(), mode: mode);
});
