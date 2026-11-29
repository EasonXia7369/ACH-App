import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../class/class_providers.dart';
import '../class/models.dart';
import '../../core/utils/dates.dart';

/// 看板聚合数据：一次拉齐今日值日/课程/作业/考勤异常。
class BoardData {
  const BoardData({
    required this.day,
    required this.duty,
    required this.timetable,
    required this.tasks,
    required this.attendance,
  });

  final String day;
  final DutyToday duty;
  final TimetableToday timetable;
  final List<HomeworkTask> tasks;
  final List<AttendanceRecord> attendance;

  int get abnormalCount => attendance.length;
}

final boardDataProvider =
    FutureProvider.autoDispose<BoardData>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) {
    throw StateError('NO_CLASS');
  }
  final repo = ref.watch(classRepositoryProvider);
  final today = todayString();

  final results = await Future.wait([
    repo.dutyToday(cls.id),
    repo.timetableToday(cls.id),
    repo.hwTasks(cls.id, today, today),
    repo.attendance(cls.id, today),
  ]);

  return BoardData(
    day: today,
    duty: results[0] as DutyToday,
    timetable: results[1] as TimetableToday,
    tasks: results[2] as List<HomeworkTask>,
    attendance: results[3] as List<AttendanceRecord>,
  );
});
