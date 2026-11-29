// 管理域模型：年级汇总 / 校管理 / 平台超管。

class GradeInfo {
  const GradeInfo({
    required this.id,
    required this.name,
    this.schoolName,
    this.classCount = 0,
  });

  final int id;
  final String name;
  final String? schoolName;
  final int classCount;

  factory GradeInfo.fromJson(Map<String, dynamic> json) => GradeInfo(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        schoolName: json['school_name'] as String?,
        classCount: json['class_count'] as int? ?? 0,
      );
}

class GradeClassSummary {
  const GradeClassSummary({
    required this.id,
    required this.name,
    this.teacherName,
    this.studentCount = 0,
    this.present = 0,
    this.leave = 0,
    this.late = 0,
    this.absent = 0,
    this.violate = 0,
    this.tasks = const [],
  });

  final int id;
  final String name;
  final String? teacherName;
  final int studentCount;
  final int present;
  final int leave;
  final int late;
  final int absent;
  final int violate;
  final List<Map<String, String>> tasks;

  factory GradeClassSummary.fromJson(Map<String, dynamic> json) =>
      GradeClassSummary(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        teacherName: json['teacher_name'] as String?,
        studentCount: json['student_count'] as int? ?? 0,
        present: json['present'] as int? ?? 0,
        leave: json['leave'] as int? ?? 0,
        late: json['late'] as int? ?? 0,
        absent: json['absent'] as int? ?? 0,
        violate: json['violate'] as int? ?? 0,
        tasks: (json['tasks'] as List<dynamic>? ?? const [])
            .map((e) => Map<String, String>.from(e as Map))
            .toList(),
      );
}

class TeacherAccount {
  const TeacherAccount({
    required this.id,
    required this.name,
    required this.role,
    this.schoolId,
    this.schoolName,
    this.classCount = 0,
  });

  final int id;
  final String name;
  final String role;
  final int? schoolId;
  final String? schoolName;
  final int classCount;

  factory TeacherAccount.fromJson(Map<String, dynamic> json) =>
      TeacherAccount(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        role: json['role'] as String,
        schoolId: json['school_id'] == null
            ? null
            : (json['school_id'] as num).toInt(),
        schoolName: json['school_name'] as String?,
        classCount: json['class_count'] as int? ?? 0,
      );
}

class AdminClassInfo {
  const AdminClassInfo({
    required this.id,
    required this.name,
    this.gradeId,
    this.teacherId,
    this.teacherName,
    this.studentCount = 0,
  });

  final int id;
  final String name;
  final int? gradeId;
  final int? teacherId;
  final String? teacherName;
  final int studentCount;

  factory AdminClassInfo.fromJson(Map<String, dynamic> json) =>
      AdminClassInfo(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        gradeId: json['grade_id'] == null
            ? null
            : (json['grade_id'] as num).toInt(),
        teacherId: json['teacher_id'] == null
            ? null
            : (json['teacher_id'] as num).toInt(),
        teacherName: json['teacher_name'] as String?,
        studentCount: json['student_count'] as int? ?? 0,
      );
}

class InviteCode {
  const InviteCode({
    required this.code,
    required this.role,
    this.schoolId,
    this.expiresAt,
  });

  final String code;
  final String role;
  final int? schoolId;
  final String? expiresAt;

  factory InviteCode.fromJson(Map<String, dynamic> json) => InviteCode(
        code: json['code'] as String,
        role: json['role'] as String,
        schoolId: json['school_id'] == null
            ? null
            : (json['school_id'] as num).toInt(),
        expiresAt: json['expires_at'] as String?,
      );
}

class SchoolInfo {
  const SchoolInfo({
    required this.id,
    required this.name,
    this.classCount = 0,
    this.teacherCount = 0,
  });

  final int id;
  final String name;
  final int classCount;
  final int teacherCount;

  factory SchoolInfo.fromJson(Map<String, dynamic> json) => SchoolInfo(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        classCount: json['class_count'] as int? ?? 0,
        teacherCount: json['teacher_count'] as int? ?? 0,
      );
}

class GradeAdminInfo {
  const GradeAdminInfo({
    required this.id,
    required this.name,
    this.directors = const [],
    this.directorIds = const [],
    this.sort = 0,
  });

  final int id;
  final String name;
  final List<String> directors;
  final List<int> directorIds;
  final int sort;

  factory GradeAdminInfo.fromJson(Map<String, dynamic> json) =>
      GradeAdminInfo(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        directors: (json['directors'] as List<dynamic>? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map)['name'] as String?)
            .whereType<String>()
            .toList(),
        directorIds: (json['director_ids'] as List<dynamic>? ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        sort: json['sort'] as int? ?? 0,
      );
}
