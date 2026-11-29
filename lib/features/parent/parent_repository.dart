// 家长端数据层。家长令牌（ptk）通过 query 参数携带，
// 避免与教师端 Bearer Authorization 头互相覆盖。

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../messages/models.dart' show ParentMessage;
import '../../core/api/models.dart' show ConsentInfo;

class ParentLookupResult {
  const ParentLookupResult({required this.key, required this.className});

  final String key;
  final String className;

  factory ParentLookupResult.fromJson(Map<String, dynamic> json) =>
      ParentLookupResult(
        key: json['key'] as String,
        className: json['class_name'] as String,
      );
}

class ParentHomework {
  const ParentHomework({required this.subject, this.content});

  final String subject;
  final String? content;

  factory ParentHomework.fromJson(Map<String, dynamic> json) =>
      ParentHomework(
        subject: json['subject'] as String,
        content: json['content'] as String?,
      );
}

class ParentAttendance {
  const ParentAttendance({
    required this.student,
    required this.slot,
    required this.status,
    this.note,
  });

  final String student;
  final String slot;
  final String status;
  final String? note;

  factory ParentAttendance.fromJson(Map<String, dynamic> json) =>
      ParentAttendance(
        student: json['student'] as String,
        slot: json['slot'] as String,
        status: json['status'] as String,
        note: json['note'] as String?,
      );
}

class ParentWeekly {
  const ParentWeekly({
    required this.student,
    required this.leave,
    required this.late,
    required this.absent,
    required this.violate,
  });

  final String student;
  final int leave;
  final int late;
  final int absent;
  final int violate;

  factory ParentWeekly.fromJson(Map<String, dynamic> json) => ParentWeekly(
        student: json['student'] as String,
        leave: (json['leave'] as num?)?.toInt() ?? 0,
        late: (json['late'] as num?)?.toInt() ?? 0,
        absent: (json['absent'] as num?)?.toInt() ?? 0,
        violate: (json['violate'] as num?)?.toInt() ?? 0,
      );
}

class ParentTimetableRow {
  const ParentTimetableRow({
    required this.period,
    required this.subject,
    this.teacher,
  });

  final int period;
  final String subject;
  final String? teacher;

  factory ParentTimetableRow.fromJson(Map<String, dynamic> json) =>
      ParentTimetableRow(
        period: (json['period'] as num).toInt(),
        subject: json['subject'] as String,
        teacher: json['teacher'] as String?,
      );
}

class ParentBoundStudent {
  const ParentBoundStudent({required this.name, this.studentNo});

  final String name;
  final String? studentNo;

  factory ParentBoundStudent.fromJson(Map<String, dynamic> json) =>
      ParentBoundStudent(
        name: json['name'] as String,
        studentNo: json['student_no'] as String?,
      );
}

class ParentHome {
  const ParentHome({
    required this.className,
    required this.day,
    required this.homework,
    required this.attendanceToday,
    required this.weekly,
    required this.timetable,
    this.boundStudent,
    this.consent,
  });

  final String className;
  final String day;
  final List<ParentHomework> homework;
  final List<ParentAttendance> attendanceToday;
  final List<ParentWeekly> weekly;
  final List<ParentTimetableRow> timetable;
  final ParentBoundStudent? boundStudent;
  final ConsentInfo? consent;

  bool get isBound => boundStudent != null;

  factory ParentHome.fromJson(Map<String, dynamic> json) => ParentHome(
        className: json['class_name'] as String,
        day: json['day'] as String,
        homework: (json['homework'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  ParentHomework.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        attendanceToday: (json['attendance_today'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  ParentAttendance.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        weekly: (json['weekly'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  ParentWeekly.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        timetable: (json['timetable'] as List<dynamic>? ?? const [])
            .map(
              (e) => ParentTimetableRow.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
        boundStudent: json['bound_student'] == null
            ? null
            : ParentBoundStudent.fromJson(
                Map<String, dynamic>.from(json['bound_student'] as Map),
              ),
        consent: json['consent'] == null
            ? null
            : ConsentInfo.fromJson(
                Map<String, dynamic>.from(json['consent'] as Map),
              ),
      );
}

class ParentSubjectScore {
  const ParentSubjectScore({
    required this.score,
    required this.full,
    required this.avg,
    this.schoolRank,
  });

  final int? score;
  final int full;
  final double? avg;
  final int? schoolRank;

  factory ParentSubjectScore.fromJson(Map<String, dynamic> json) =>
      ParentSubjectScore(
        score: json['score'] == null ? null : (json['score'] as num).toInt(),
        full: (json['full'] as num?)?.toInt() ?? 0,
        avg: json['avg'] == null ? null : (json['avg'] as num).toDouble(),
        schoolRank: json['school_rank'] == null
            ? null
            : (json['school_rank'] as num).toInt(),
      );
}

class ParentExamComment {
  const ParentExamComment({required this.text, this.updatedAt});

  final String text;
  final String? updatedAt;

  factory ParentExamComment.fromJson(Map<String, dynamic> json) =>
      ParentExamComment(
        text: json['text'] as String? ?? '',
        updatedAt: json['updated_at'] as String?,
      );
}

class ParentExam {
  const ParentExam({
    required this.id,
    required this.name,
    required this.day,
    required this.scores,
    this.comment,
  });

  final int id;
  final String name;
  final String day;
  final Map<String, ParentSubjectScore> scores;
  final ParentExamComment? comment;

  factory ParentExam.fromJson(Map<String, dynamic> json) => ParentExam(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        day: json['day'] as String,
        scores: (json['scores'] as Map<String, dynamic>? ?? const {}).map(
          (k, v) => MapEntry(
            k,
            ParentSubjectScore.fromJson(Map<String, dynamic>.from(v as Map)),
          ),
        ),
        comment: json['comment'] == null
            ? null
            : ParentExamComment.fromJson(
                Map<String, dynamic>.from(json['comment'] as Map),
              ),
      );
}

const kParentRelations = ['爸爸', '妈妈', '爷爷', '奶奶', '外公', '外婆', '其他'];

class ParentRepository {
  ParentRepository(this._dio);

  final Dio _dio;

  Future<ParentLookupResult> lookup(String code) async {
    final r = await _dio.get(
      '/api/parent-lookup-code',
      queryParameters: {'code': code},
    );
    return ParentLookupResult.fromJson(asMap(r.data));
  }

  Future<ParentHome> view(String key, {String? ptk}) async {
    final r = await _dio.get(
      '/api/parent/$key',
      queryParameters: {'ptk': ?ptk},
    );
    return ParentHome.fromJson(asMap(r.data));
  }

  /// 绑定孩子：身份证后六位（5 位数字 + 数字或 X）。429 = 限流。
  Future<(String token, ParentBoundStudent, ConsentInfo?)> bind(
    String key,
    String idTail,
  ) async {
    final r = await _dio.post(
      '/api/parent/$key/bind',
      data: {'id_tail': idTail},
    );
    final data = asMap(r.data);
    return (
      data['token'] as String,
      ParentBoundStudent.fromJson(
        Map<String, dynamic>.from(data['student'] as Map),
      ),
      data['consent'] == null
          ? null
          : ConsentInfo.fromJson(
              Map<String, dynamic>.from(data['consent'] as Map),
            ),
    );
  }

  Future<void> agreeConsent(String key, String ptk, String version) async {
    await _dio.post(
      '/api/parent/$key/consent',
      queryParameters: {'ptk': ptk},
      data: {'version': version},
    );
  }

  Future<List<ParentExam>> exams(String key, String ptk) async {
    final r = await _dio.get(
      '/api/parent/$key/exams',
      queryParameters: {'ptk': ptk},
    );
    return (asMap(r.data)['exams'] as List<dynamic>? ?? const [])
        .map((e) => ParentExam.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<ParentMessage>> messages(
    String key, {
    String? ptk,
    int after = 0,
  }) async {
    final r = await _dio.get(
      '/api/parent/$key/messages',
      queryParameters: {'ptk': ?ptk, 'after': after},
    );
    return (asMap(r.data)['messages'] as List<dynamic>? ?? const [])
        .map(
          (e) => ParentMessage.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<void> sendMessage(
    String key,
    String ptk, {
    required String body,
    required String relation,
  }) async {
    await _dio.post(
      '/api/parent/$key/messages',
      queryParameters: {'ptk': ptk},
      data: {'body': body, 'relation': relation},
    );
  }
}

final parentRepositoryProvider = Provider<ParentRepository>(
  (ref) => ParentRepository(ref.watch(dioProvider)),
);

/// 家长会话持久化：key + ptk（ptk 长效，教师解绑后失效）。
class ParentSession extends Notifier<(String, String?)?> {
  static const _kKey = 'ark-parent-key';
  static const _kPtk = 'ark-ptk';

  @override
  (String, String?)? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    final key = p.getString(_kKey);
    if (key != null && key.isNotEmpty) {
      state = (key, p.getString(_kPtk));
    }
  }

  Future<void> save(String key, String? ptk) async {
    state = (key, ptk);
    final p = await SharedPreferences.getInstance();
    await p.setString(_kKey, key);
    if (ptk != null) {
      await p.setString(_kPtk, ptk);
    }
  }

  Future<void> clear() async {
    state = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_kKey);
    await p.remove(_kPtk);
  }
}

final parentSessionProvider =
    NotifierProvider<ParentSession, (String, String?)?>(ParentSession.new);

/// 家长视图聚合。
final parentHomeProvider = FutureProvider.autoDispose<ParentHome>((ref) async {
  final session = ref.watch(parentSessionProvider);
  if (session == null) throw StateError('NO_PARENT');
  final (key, ptk) = session;
  return ref.watch(parentRepositoryProvider).view(key, ptk: ptk);
});

/// 孩子历次成绩（需绑定）。
final parentExamsProvider =
    FutureProvider.autoDispose<List<ParentExam>>((ref) async {
  final session = ref.watch(parentSessionProvider);
  if (session == null || session.$2 == null) throw StateError('NOT_BOUND');
  final (key, ptk) = session;
  return ref.watch(parentRepositoryProvider).exams(key, ptk!);
});

/// 家长留言对话串。
final parentThreadProvider =
    FutureProvider.autoDispose<List<ParentMessage>>((ref) async {
  final session = ref.watch(parentSessionProvider);
  if (session == null) throw StateError('NO_PARENT');
  final (key, ptk) = session;
  return ref.watch(parentRepositoryProvider).messages(key, ptk: ptk);
});
