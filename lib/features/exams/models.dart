import '../../core/api/json.dart';
// 考试与成绩域模型。`scores` 的键是科目名，值可空（null = 缺考，不落库）。

class ExamSubject {
  const ExamSubject({required this.subject, required this.full});

  final String subject;
  final int full;

  factory ExamSubject.fromJson(Map<String, dynamic> json) => ExamSubject(
        subject: json['subject'] as String,
        full: (json['full'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {'subject': subject, 'full': full};
}

class Exam {
  const Exam({
    required this.id,
    required this.name,
    required this.day,
    required this.subjects,
  });

  final int id;
  final String name;
  final String day;
  final List<ExamSubject> subjects;

  factory Exam.fromJson(Map<String, dynamic> json) => Exam(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        day: json['day'] as String,
        subjects: (json['subjects'] as List<dynamic>? ?? const [])
            .map(
              (e) => ExamSubject.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
}

class ExamStudent {
  const ExamStudent({
    required this.id,
    required this.name,
    required this.seq,
    this.active = true,
    this.scores = const {},
    this.ranks = const {},
    this.total,
    this.absent = const [],
    this.rank,
  });

  final int id;
  final String name;
  final int seq;
  final bool active;

  /// 科目名 → 分数（null = 缺考）
  final Map<String, int?> scores;

  /// 科目名 → {class, school}
  final Map<String, Map<String, int?>> ranks;
  final int? total;
  final List<String> absent;
  final int? rank;

  factory ExamStudent.fromJson(Map<String, dynamic> json) {
    Map<String, int?> parseScores(dynamic v) => Map<String, int?>.from(
          (v as Map<String, dynamic>? ?? const {}).map(
            (k, value) => MapEntry(k, value == null ? null : (value as num).toInt()),
          ),
        );

    Map<String, Map<String, int?>> parseRanks(dynamic v) =>
        (v as Map<String, dynamic>? ?? const {}).map(
          (k, value) => MapEntry(
            k,
            Map<String, int?>.from(
              (value as Map<String, dynamic>? ?? const {}).map(
                (k2, v2) => MapEntry(
                    k2, v2 == null ? null : (v2 as num).toInt()),
              ),
            ),
          ),
        );

    return ExamStudent(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
      seq: json['seq'] as int? ?? 0,
      active: jsonBool(json['active']) ?? true,
      scores: parseScores(json['scores']),
      ranks: parseRanks(json['ranks']),
      total: json['total'] == null ? null : (json['total'] as num).toInt(),
      absent:
          (json['absent'] as List<dynamic>? ?? const []).cast<String>(),
      rank: json['rank'] == null ? null : (json['rank'] as num).toInt(),
    );
  }
}

class SubjectStats {
  const SubjectStats({
    required this.count,
    required this.absent,
    required this.avg,
    required this.max,
    required this.min,
    required this.passRate,
    required this.excellentRate,
  });

  final int count;
  final int absent;
  final double avg;
  final double max;
  final double min;

  /// 0-1
  final double passRate;
  final double excellentRate;

  factory SubjectStats.fromJson(Map<String, dynamic> json) => SubjectStats(
        count: (json['count'] as num?)?.toInt() ?? 0,
        absent: (json['absent'] as num?)?.toInt() ?? 0,
        avg: (json['avg'] as num?)?.toDouble() ?? 0,
        max: (json['max'] as num?)?.toDouble() ?? 0,
        min: (json['min'] as num?)?.toDouble() ?? 0,
        passRate: (json['passRate'] as num?)?.toDouble() ?? 0,
        excellentRate: (json['excellentRate'] as num?)?.toDouble() ?? 0,
      );
}

class ExamDetail {
  const ExamDetail({
    required this.exam,
    required this.students,
    required this.stats,
  });

  final Exam exam;
  final List<ExamStudent> students;
  final Map<String, SubjectStats> stats;

  factory ExamDetail.fromJson(Map<String, dynamic> json) => ExamDetail(
        exam: Exam.fromJson(json['exam'] as Map<String, dynamic>),
        students: (json['students'] as List<dynamic>? ?? const [])
            .map(
              (e) => ExamStudent.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        stats: (json['stats'] as Map<String, dynamic>? ?? const {}).map(
          (k, v) =>
              MapEntry(k, SubjectStats.fromJson(Map<String, dynamic>.from(v))),
        ),
      );
}

/// 录分行：score null = 缺考（服务端不写入）；班名/校名排名可空。
class ScoreRow {
  const ScoreRow({
    required this.studentId,
    required this.scores,
    this.classRanks = const {},
    this.schoolRanks = const {},
  });

  final int studentId;
  final Map<String, int?> scores;
  final Map<String, int?> classRanks;
  final Map<String, int?> schoolRanks;
}
