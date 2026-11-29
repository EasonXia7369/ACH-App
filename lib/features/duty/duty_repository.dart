import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../class/models.dart';

/// 一周的值日表：weekday(1-7) → 成员列表。
class DutyWeek {
  const DutyWeek({required this.weekStart, required this.days});

  final String weekStart;
  final Map<int, List<DutyMember>> days;
}

/// 值日表接口：按周查看与按天覆盖排班。
class DutyRepository {
  DutyRepository(this._dio);

  final Dio _dio;

  Future<DutyWeek> week(int classId, String weekStart) async {
    final r = await _dio.get(
      '/api/classes/$classId/duty',
      queryParameters: {'week': weekStart},
    );
    final data = asMap(r.data);
    final days = <int, List<DutyMember>>{};
    for (final e in data['days'] as List<dynamic>? ?? const []) {
      final day = Map<String, dynamic>.from(e as Map);
      final weekday = (day['weekday'] as num).toInt();
      days[weekday] = (day['members'] as List<dynamic>? ?? const [])
          .map((m) => DutyMember.fromJson(Map<String, dynamic>.from(m as Map)))
          .toList();
    }
    return DutyWeek(
      weekStart: data['week_start'] as String? ?? weekStart,
      days: days,
    );
  }

  /// 覆盖某天排班。
  Future<void> saveDay(
    int classId, {
    required String weekStart,
    required int weekday,
    required List<DutyMember> members,
  }) async {
    await _dio.put(
      '/api/classes/$classId/duty',
      data: {
        'week_start': weekStart,
        'weekday': weekday,
        'members': [
          for (final m in members)
            {'student_id': m.studentId, if (m.role != null) 'role': m.role},
        ],
      },
    );
  }
}

final dutyRepositoryProvider = Provider<DutyRepository>(
  (ref) => DutyRepository(ref.watch(dioProvider)),
);
