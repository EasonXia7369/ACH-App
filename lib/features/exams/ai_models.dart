import '../../core/api/json.dart';
// AI 相关域模型：考试总结 / 逐生点评 / 智能导入。

class ExamSummaryData {
  const ExamSummaryData({
    required this.overall,
    required this.strengths,
    required this.weaknesses,
    required this.attention,
    required this.actions,
  });

  final String overall;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<SummaryAttention> attention;
  final List<String> actions;

  factory ExamSummaryData.fromJson(Map<String, dynamic> json) =>
      ExamSummaryData(
        overall: json['overall'] as String? ?? '',
        strengths: (json['strengths'] as List<dynamic>? ?? const [])
            .cast<String>(),
        weaknesses: (json['weaknesses'] as List<dynamic>? ?? const [])
            .cast<String>(),
        attention: (json['attention'] as List<dynamic>? ?? const [])
            .map(
              (e) => SummaryAttention.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
        actions: (json['actions'] as List<dynamic>? ?? const []).cast<String>(),
      );
}

class SummaryAttention {
  const SummaryAttention({required this.name, required this.reason});

  final String name;
  final String reason;

  factory SummaryAttention.fromJson(Map<String, dynamic> json) =>
      SummaryAttention(
        name: json['name'] as String,
        reason: json['reason'] as String? ?? '',
      );
}

class ExamComment {
  const ExamComment({
    required this.studentId,
    required this.text,
    this.updatedAt,
  });

  final int studentId;
  final String text;
  final String? updatedAt;

  factory ExamComment.fromJson(Map<String, dynamic> json) => ExamComment(
        studentId: (json['student_id'] as num).toInt(),
        text: json['text'] as String? ?? '',
        updatedAt: json['updated_at'] as String?,
      );
}

/// 历次趋势：整体系列 + 逐生轨迹。
class TrendSeriesItem {
  const TrendSeriesItem({
    required this.examId,
    required this.name,
    required this.day,
    required this.subjectAvgs,
    required this.totalAvg,
    required this.totalFull,
  });

  final int examId;
  final String name;
  final String day;
  final Map<String, double?> subjectAvgs;
  final double? totalAvg;
  final int? totalFull;

  factory TrendSeriesItem.fromJson(Map<String, dynamic> json) =>
      TrendSeriesItem(
        examId: (json['exam_id'] as num).toInt(),
        name: json['name'] as String,
        day: json['day'] as String,
        subjectAvgs: (json['subjectAvgs'] as Map<String, dynamic>? ?? const {})
            .map(
              (k, v) => MapEntry(
                  k, v == null ? null : (v as num).toDouble()),
            ),
        totalAvg: json['totalAvg'] == null
            ? null
            : (json['totalAvg'] as num).toDouble(),
        totalFull: json['totalFull'] == null
            ? null
            : (json['totalFull'] as num).toInt(),
      );
}

class TrendStudentExam {
  const TrendStudentExam({
    required this.examId,
    required this.name,
    required this.day,
    required this.scores,
    required this.total,
  });

  final int examId;
  final String name;
  final String day;
  final Map<String, int?> scores;
  final int? total;

  factory TrendStudentExam.fromJson(Map<String, dynamic> json) =>
      TrendStudentExam(
        examId: (json['exam_id'] as num).toInt(),
        name: json['name'] as String,
        day: json['day'] as String,
        scores: (json['scores'] as Map<String, dynamic>? ?? const {}).map(
          (k, v) =>
              MapEntry(k, v == null ? null : (v as num).toInt()),
        ),
        total: json['total'] == null ? null : (json['total'] as num).toInt(),
      );
}

class TrendStudent {
  const TrendStudent({
    required this.id,
    required this.name,
    required this.seq,
    required this.exams,
  });

  final int id;
  final String name;
  final int seq;
  final List<TrendStudentExam> exams;

  factory TrendStudent.fromJson(Map<String, dynamic> json) => TrendStudent(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        seq: json['seq'] as int? ?? 0,
        exams: (json['exams'] as List<dynamic>? ?? const [])
            .map(
              (e) => TrendStudentExam.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
      );
}

class ExamTrends {
  const ExamTrends({required this.series, required this.students});

  final List<TrendSeriesItem> series;
  final List<TrendStudent> students;

  factory ExamTrends.fromJson(Map<String, dynamic> json) => ExamTrends(
        series: (json['series'] as List<dynamic>? ?? const [])
            .map(
              (e) => TrendSeriesItem.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
        students: (json['students'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  TrendStudent.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
}

/// AI 智能导入解析结果。
class ImportRow {
  const ImportRow({
    required this.name,
    this.studentId,
    required this.matched,
    required this.scores,
    required this.classRanks,
    required this.schoolRanks,
  });

  final String name;
  final int? studentId;
  final bool matched;
  final Map<String, int?> scores;
  final Map<String, int?> classRanks;
  final Map<String, int?> schoolRanks;

  factory ImportRow.fromJson(Map<String, dynamic> json) => ImportRow(
        name: json['name'] as String,
        studentId: json['student_id'] == null
            ? null
            : (json['student_id'] as num).toInt(),
        matched: jsonBool(json['matched']) ?? false,
        scores: (json['scores'] as Map<String, dynamic>? ?? const {}).map(
          (k, v) => MapEntry(k, v == null ? null : (v as num).toInt()),
        ),
        classRanks: (json['class_ranks'] as Map<String, dynamic>? ?? const {})
            .map(
              (k, v) => MapEntry(k, v == null ? null : (v as num).toInt()),
            ),
        schoolRanks: (json['school_ranks'] as Map<String, dynamic>? ?? const {})
            .map(
              (k, v) => MapEntry(k, v == null ? null : (v as num).toInt()),
            ),
      );
}

class ImportParseResult {
  const ImportParseResult({
    required this.subjects,
    required this.rows,
    required this.totalMatched,
    required this.totalRows,
  });

  final List<String> subjects;
  final List<ImportRow> rows;
  final int totalMatched;
  final int totalRows;

  factory ImportParseResult.fromJson(Map<String, dynamic> json) =>
      ImportParseResult(
        subjects: (json['subjects'] as List<dynamic>? ?? const [])
            .cast<String>(),
        rows: (json['rows'] as List<dynamic>? ?? const [])
            .map(
              (e) => ImportRow.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        totalMatched: (json['total_matched'] as num?)?.toInt() ?? 0,
        totalRows: (json['total_rows'] as num?)?.toInt() ?? 0,
      );
}
