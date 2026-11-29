import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import 'models.dart';

/// 班级相关接口的轻封装。日期参数一律 `YYYY-MM-DD`。
class ClassRepository {
  ClassRepository(this._dio);

  final Dio _dio;

  Future<List<ClassInfo>> list() async {
    final r = await _dio.get('/api/classes');
    return (asMap(r.data)['classes'] as List<dynamic>? ?? const [])
        .map((e) => ClassInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<ClassDetail> detail(int classId) async {
    final r = await _dio.get('/api/classes/$classId');
    return ClassDetail.fromJson(asMap(r.data));
  }

  Future<DutyToday> dutyToday(int classId) async {
    final r = await _dio.get('/api/classes/$classId/duty/today');
    return DutyToday.fromJson(asMap(r.data));
  }

  Future<TimetableToday> timetableToday(int classId) async {
    final r = await _dio.get('/api/classes/$classId/timetable/today');
    return TimetableToday.fromJson(asMap(r.data));
  }

  Future<List<HomeworkTask>> hwTasks(int classId, String from, String to) async {
    final r = await _dio.get(
      '/api/classes/$classId/hw-tasks',
      queryParameters: {'from': from, 'to': to},
    );
    return (asMap(r.data)['tasks'] as List<dynamic>? ?? const [])
        .map((e) => HomeworkTask.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<AttendanceRecord>> attendance(int classId, String day) async {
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
}

final classRepositoryProvider =
    Provider<ClassRepository>((ref) => ClassRepository(ref.watch(dioProvider)));

/// 我的班级列表。
final classesProvider = FutureProvider<List<ClassInfo>>(
  (ref) => ref.watch(classRepositoryProvider).list(),
);

/// 当前班级详情（含学生名单）。
final classDetailProvider =
    FutureProvider.autoDispose<ClassDetail>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(classRepositoryProvider).detail(cls.id);
});

/// 当前选中的班级 id，本地持久化（切换班级后看板/作业/成绩/消息共用）。
class CurrentClassId extends Notifier<int?> {
  @override
  int? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    final saved = p.getInt(_kCurrentClass);
    if (saved != null) {
      state = saved;
    }
  }

  static const _kCurrentClass = 'ark-current-class';

  void select(int id) {
    state = id;
    SharedPreferences.getInstance().then((p) => p.setInt(_kCurrentClass, id));
  }
}

final currentClassIdProvider =
    NotifierProvider<CurrentClassId, int?>(CurrentClassId.new);

/// 当前班级对象（classes 加载后自动对齐；首次使用自动选第一个班）。
final currentClassProvider = Provider<ClassInfo?>((ref) {
  final classes = ref.watch(classesProvider).value;
  if (classes == null || classes.isEmpty) return null;
  final id = ref.watch(currentClassIdProvider);
  if (id == null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 首次进入自动选中第一个班，避免所有页面空转。
      ref.read(currentClassIdProvider.notifier).select(classes.first.id);
    });
    return classes.first;
  }
  for (final c in classes) {
    if (c.id == id) return c;
  }
  return classes.first;
});
