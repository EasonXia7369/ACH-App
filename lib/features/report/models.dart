import '../../core/api/json.dart';
// 周月报域模型：report 聚合端点（GET /api/classes/:id/report?from=&to=）。

class ReportAttendanceRow {
  const ReportAttendanceRow({
    required this.seq,
    required this.name,
    required this.leave,
    required this.late,
    required this.absent,
    required this.violate,
    required this.total,
  });

  final int seq;
  final String name;
  final int leave;
  final int late;
  final int absent;
  final int violate;
  final int total;

  factory ReportAttendanceRow.fromJson(Map<String, dynamic> json) =>
      ReportAttendanceRow(
        seq: json['seq'] as int? ?? 0,
        name: json['name'] as String,
        leave: (json['leave'] as num?)?.toInt() ?? 0,
        late: (json['late'] as num?)?.toInt() ?? 0,
        absent: (json['absent'] as num?)?.toInt() ?? 0,
        violate: (json['violate'] as num?)?.toInt() ?? 0,
        total: (json['total'] as num?)?.toInt() ?? 0,
      );
}

class ReportViolation {
  const ReportViolation({
    required this.day,
    required this.name,
    required this.slot,
    this.note,
  });

  final String day;
  final String name;
  final String slot;
  final String? note;

  factory ReportViolation.fromJson(Map<String, dynamic> json) =>
      ReportViolation(
        day: json['day'] as String,
        name: json['name'] as String,
        slot: json['slot'] as String,
        note: json['note'] as String?,
      );
}

class ReportLeave {
  const ReportLeave({
    required this.fromDay,
    required this.toDay,
    required this.name,
    this.reason,
  });

  final String fromDay;
  final String toDay;
  final String name;
  final String? reason;

  factory ReportLeave.fromJson(Map<String, dynamic> json) => ReportLeave(
        fromDay: json['from_day'] as String,
        toDay: json['to_day'] as String,
        name: json['name'] as String,
        reason: json['reason'] as String?,
      );
}

class ReportHomework {
  const ReportHomework({required this.name, required this.count, this.detail = const []});

  final String name;
  final int count;
  final List<String> detail;

  factory ReportHomework.fromJson(Map<String, dynamic> json) => ReportHomework(
        name: json['name'] as String,
        count: (json['count'] as num?)?.toInt() ?? 0,
        detail: (json['detail'] as List<dynamic>? ?? const []).cast<String>(),
      );
}

/// 按日出勤趋势（rate = 当日无异常学生占比 0-1）。
class ReportDaily {
  const ReportDaily({
    required this.day,
    required this.leave,
    required this.late,
    required this.absent,
    required this.violate,
    required this.rate,
  });

  final String day;
  final int leave;
  final int late;
  final int absent;
  final int violate;
  final double rate;

  factory ReportDaily.fromJson(Map<String, dynamic> json) => ReportDaily(
        day: json['day'] as String,
        leave: (json['leave'] as num?)?.toInt() ?? 0,
        late: (json['late'] as num?)?.toInt() ?? 0,
        absent: (json['absent'] as num?)?.toInt() ?? 0,
        violate: (json['violate'] as num?)?.toInt() ?? 0,
        rate: (json['rate'] as num?)?.toDouble() ?? 0,
      );
}

class ClassReport {
  const ClassReport({
    required this.from,
    required this.to,
    required this.totalStudents,
    required this.attendance,
    required this.violations,
    required this.leaveNames,
    required this.leaves,
    required this.homework,
    required this.daily,
  });

  final String from;
  final String to;
  final int totalStudents;
  final List<ReportAttendanceRow> attendance;
  final List<ReportViolation> violations;
  final List<String> leaveNames;
  final List<ReportLeave> leaves;
  final List<ReportHomework> homework;
  final List<ReportDaily> daily;

  factory ClassReport.fromJson(Map<String, dynamic> json) => ClassReport(
        from: json['from'] as String,
        to: json['to'] as String,
        totalStudents: (json['total_students'] as num?)?.toInt() ?? 0,
        attendance: (json['attendance'] as List<dynamic>? ?? const [])
            .map(
              (e) => ReportAttendanceRow.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
        violations: (json['violations'] as List<dynamic>? ?? const [])
            .map(
              (e) => ReportViolation.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
        leaveNames: (json['leave_names'] as List<dynamic>? ?? const [])
            .cast<String>(),
        leaves: (json['leaves'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  ReportLeave.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        homework: (json['homework'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  ReportHomework.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        daily: (json['daily'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  ReportDaily.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
}

/// AI 周总结。
class ReportSummary {
  const ReportSummary({required this.text, required this.cached});

  final String text;
  final bool cached;

  factory ReportSummary.fromJson(Map<String, dynamic> json) => ReportSummary(
        text: json['text'] as String? ?? '',
        cached: jsonBool(json['cached']) ?? false,
      );
}
