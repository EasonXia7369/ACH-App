import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/utils/dates.dart';
import 'models.dart';

/// 管理域仓库：年级汇总 / 校管理 / 平台超管。
class AdminRepository {
  AdminRepository(this._dio);

  final Dio _dio;

  // ── 年级汇总（主任/校管理员/超管） ──

  Future<List<GradeInfo>> gradesMine() async {
    final r = await _dio.get('/api/grades/mine');
    return (asMap(r.data)['grades'] as List<dynamic>? ?? const [])
        .map((e) => GradeInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<GradeClassSummary>> gradeSummary(
    int gradeId, {
    String? day,
    String? to,
  }) async {
    final r = await _dio.get(
      '/api/grades/$gradeId/summary',
      queryParameters: {'day': day ?? todayString(), 'to': ?to},
    );
    return (asMap(r.data)['classes'] as List<dynamic>? ?? const [])
        .map(
          (e) =>
              GradeClassSummary.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  // ── 校管理（schoolId != null） ──

  Future<(List<TeacherAccount>, List<GradeAdminInfo>, List<AdminClassInfo>)>
      schoolOverview() async {
    final r = await _dio.get('/api/school/overview');
    final data = asMap(r.data);
    final teachers = (data['teachers'] as List<dynamic>? ?? const [])
        .map(
          (e) =>
              TeacherAccount.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    final grades = (data['grades'] as List<dynamic>? ?? const [])
        .map(
          (e) =>
              GradeAdminInfo.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    final classes = (data['classes'] as List<dynamic>? ?? const [])
        .map(
          (e) =>
              AdminClassInfo.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
    return (teachers, grades, classes);
  }

  Future<void> createSchoolGrade(String name) async {
    await _dio.post('/api/school/grades', data: {'name': name});
  }

  Future<void> setGradeDirectors(int gradeId, List<int> userIds) async {
    await _dio.put(
      '/api/school/grades/$gradeId/directors',
      data: {'user_ids': userIds},
    );
  }

  Future<void> createSchoolClass({
    required String name,
    required int teacherId,
    int? gradeId,
  }) async {
    await _dio.post(
      '/api/school/classes',
      data: {
        'name': name,
        'teacher_id': teacherId,
        'grade_id': ?gradeId,
      },
    );
  }

  Future<List<TeacherAccount>> schoolTeachers() async {
    final r = await _dio.get('/api/school/teachers');
    return (asMap(r.data)['teachers'] as List<dynamic>? ?? const [])
        .map(
          (e) =>
              TeacherAccount.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<void> createSchoolTeacher(String name, String password) async {
    await _dio.post(
      '/api/school/teachers',
      data: {'name': name, 'password': password},
    );
  }

  Future<void> resetSchoolTeacherPassword(int teacherId, String password) async {
    await _dio.post(
      '/api/school/teachers/$teacherId/reset-password',
      data: {'password': password},
    );
  }

  Future<List<InviteCode>> schoolInvites() async {
    final r = await _dio.get('/api/school/invites');
    return (asMap(r.data)['invites'] as List<dynamic>? ?? const [])
        .map((e) => InviteCode.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<InviteCode> createSchoolInvite({int? days}) async {
    final r = await _dio.post(
      '/api/school/invites',
      data: {'role': 'teacher', 'days': ?days},
    );
    return InviteCode.fromJson(asMap(r.data));
  }

  Future<List<Map<String, dynamic>>> schoolAudit({int limit = 200}) async {
    final r = await _dio.get(
      '/api/school/audit',
      queryParameters: {'limit': limit},
    );
    return (asMap(r.data)['logs'] as List<dynamic>? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  // ── 平台超管（schoolId == null） ──

  Future<List<SchoolInfo>> adminSchools() async {
    final r = await _dio.get('/api/admin/schools');
    return (asMap(r.data)['schools'] as List<dynamic>? ?? const [])
        .map((e) => SchoolInfo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<SchoolInfo> createSchool(
    String name, {
    required String adminName,
    required String adminPassword,
  }) async {
    final r = await _dio.post(
      '/api/admin/schools',
      data: {
        'name': name,
        'admin_name': adminName,
        'admin_password': adminPassword,
      },
    );
    return SchoolInfo.fromJson(asMap(r.data)['school'] as Map<String, dynamic>);
  }

  Future<List<InviteCode>> adminInvites() async {
    final r = await _dio.get('/api/admin/invites');
    return (asMap(r.data)['invites'] as List<dynamic>? ?? const [])
        .map((e) => InviteCode.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<InviteCode> createAdminInvite({
    required String role,
    int? days,
    int? schoolId,
  }) async {
    final r = await _dio.post(
      '/api/admin/invites',
      data: {
        'role': role,
        'days': ?days,
        'school_id': ?schoolId,
      },
    );
    return InviteCode.fromJson(asMap(r.data));
  }

  Future<List<TeacherAccount>> adminUsers() async {
    final r = await _dio.get('/api/admin/users');
    return (asMap(r.data)['users'] as List<dynamic>? ?? const [])
        .map(
          (e) =>
              TeacherAccount.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<void> resetAnyPassword(int userId, String password) async {
    await _dio.post(
      '/api/admin/users/$userId/reset-password',
      data: {'password': password},
    );
  }

  Future<void> transferClass(int classId, int teacherId) async {
    await _dio.post(
      '/api/admin/classes/$classId/transfer',
      data: {'teacher_id': teacherId},
    );
  }

  /// 旧 demo 数据导入（上传导出 JSON 原体）。
  Future<void> importLegacy(String jsonText) async {
    await _dio.post(
      '/api/admin/import-legacy',
      data: jsonText,
      options: Options(headers: {'Content-Type': 'application/json'}),
    );
  }
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(dioProvider)),
);

final gradesMineProvider =
    FutureProvider.autoDispose<List<GradeInfo>>((ref) {
  return ref.watch(adminRepositoryProvider).gradesMine();
});

/// 年级汇总 provider（key = gradeId）。
final gradeSummaryProvider =
    FutureProvider.autoDispose.family<List<GradeClassSummary>, int>(
  (ref, gradeId) {
    return ref.watch(adminRepositoryProvider).gradeSummary(gradeId);
  },
);
