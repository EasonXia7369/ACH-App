import '../../core/api/json.dart';
// 班级域模型：看板/作业/考勤共用。

class ClassInfo {
  const ClassInfo({
    required this.id,
    required this.name,
    this.grade,
    this.teacherId,
    this.teacherName,
    this.schoolId,
    this.subjects = const [],
    this.studentCount = 0,
    this.classCode,
  });

  final int id;
  final String name;
  final String? grade;
  final int? teacherId;
  final String? teacherName;
  final int? schoolId;
  final List<String> subjects;
  final int studentCount;
  final String? classCode;

  factory ClassInfo.fromJson(Map<String, dynamic> json) => ClassInfo(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        grade: json['grade'] as String?,
        teacherId: json['teacher_id'] == null
            ? null
            : (json['teacher_id'] as num).toInt(),
        teacherName: json['teacher_name'] as String?,
        schoolId: json['school_id'] == null
            ? null
            : (json['school_id'] as num).toInt(),
        subjects: (json['subjects'] as List<dynamic>? ?? const [])
            .map((e) => e as String)
            .toList(),
        studentCount: json['student_count'] as int? ?? 0,
        classCode: json['class_code'] as String?,
      );
}

class StudentBrief {
  const StudentBrief({
    required this.id,
    required this.name,
    required this.seq,
    this.active = true,
    this.studentNo,
  });

  final int id;
  final String name;
  final int seq;
  final bool active;
  final String? studentNo;

  factory StudentBrief.fromJson(Map<String, dynamic> json) => StudentBrief(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        seq: json['seq'] as int? ?? 0,
        active: jsonBool(json['active']) ?? true,
        studentNo: json['student_no'] as String?,
      );
}

class DutyMember {
  const DutyMember({required this.studentId, required this.name, this.role});

  final int studentId;
  final String name;
  final String? role;

  factory DutyMember.fromJson(Map<String, dynamic> json) => DutyMember(
        studentId: (json['student_id'] as num).toInt(),
        name: json['name'] as String,
        role: json['role'] as String?,
      );
}

class DutyToday {
  const DutyToday({required this.day, required this.members});

  final String day;
  final List<DutyMember> members;

  factory DutyToday.fromJson(Map<String, dynamic> json) => DutyToday(
        day: json['day'] as String,
        members: (json['members'] as List<dynamic>? ?? const [])
            .map((e) => DutyMember.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class Period {
  const Period({required this.period, required this.subject, this.teacher});

  final int period;
  final String subject;
  final String? teacher;

  factory Period.fromJson(Map<String, dynamic> json) => Period(
        period: (json['period'] as num).toInt(),
        subject: json['subject'] as String,
        teacher: json['teacher'] as String?,
      );
}

class TimetableToday {
  const TimetableToday({required this.day, required this.periods});

  final String day;
  final List<Period> periods;

  factory TimetableToday.fromJson(Map<String, dynamic> json) => TimetableToday(
        day: json['day'] as String,
        periods: (json['periods'] as List<dynamic>? ?? const [])
            .map((e) => Period.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class HomeworkTask {
  const HomeworkTask({required this.day, required this.subject, this.content});

  final String day;
  final String subject;
  final String? content;

  factory HomeworkTask.fromJson(Map<String, dynamic> json) => HomeworkTask(
        day: json['day'] as String,
        subject: json['subject'] as String,
        content: json['content'] as String?,
      );
}

/// 单日考勤异常格（出勤不落盘，只返回异常）。
class AttendanceRecord {
  const AttendanceRecord({
    required this.studentId,
    required this.slot,
    required this.status,
    this.note,
    this.name,
  });

  final int studentId;

  /// `morning` / `noon` / `evening`
  final String slot;

  /// `leave` / `late` / `absent` / `violate`
  final String status;
  final String? note;
  final String? name;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) =>
      AttendanceRecord(
        studentId: (json['student_id'] as num).toInt(),
        slot: json['slot'] as String,
        status: json['status'] as String,
        note: json['note'] as String?,
        name: json['name'] as String?,
      );
}

const kSlotLabels = {'morning': '早', 'noon': '中', 'evening': '晚'};
const kStatusLabels = {'leave': '请假', 'late': '迟到', 'absent': '旷课', 'violate': '违纪'};

/// GET /api/classes/:id 详情。
class ClassDetail {
  const ClassDetail({
    required this.classInfo,
    required this.students,
  });

  final ClassInfo classInfo;
  final List<StudentBrief> students;

  factory ClassDetail.fromJson(Map<String, dynamic> json) => ClassDetail(
        classInfo:
            ClassInfo.fromJson(Map<String, dynamic>.from(json['class'] as Map)),
        students: (json['students'] as List<dynamic>? ?? const [])
            .map(
              (e) => StudentBrief.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
}
