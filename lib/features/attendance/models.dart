// 考勤域模型：单日登记 + 月度统计。

/// 月度统计行（mode=day 按天去重 / mode=time 按次）。
class AttendanceStatRow {
  const AttendanceStatRow({
    required this.seq,
    required this.id,
    required this.name,
    required this.leave,
    required this.late,
    required this.absent,
    required this.violate,
    required this.total,
  });

  final int seq;
  final int id;
  final String name;
  final int leave;
  final int late;
  final int absent;
  final int violate;
  final int total;

  factory AttendanceStatRow.fromJson(Map<String, dynamic> json) =>
      AttendanceStatRow(
        seq: json['seq'] as int? ?? 0,
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        leave: (json['leave'] as num?)?.toInt() ?? 0,
        late: (json['late'] as num?)?.toInt() ?? 0,
        absent: (json['absent'] as num?)?.toInt() ?? 0,
        violate: (json['violate'] as num?)?.toInt() ?? 0,
        total: (json['total'] as num?)?.toInt() ?? 0,
      );
}

/// 违纪明细。
class AttendanceViolation {
  const AttendanceViolation({
    required this.day,
    required this.name,
    required this.slot,
    this.note,
  });

  final String day;
  final String name;
  final String slot;
  final String? note;

  factory AttendanceViolation.fromJson(Map<String, dynamic> json) =>
      AttendanceViolation(
        day: json['day'] as String,
        name: json['name'] as String,
        slot: json['slot'] as String,
        note: json['note'] as String?,
      );
}

/// 逐条明细（mode=time 时用于展开）。
class AttendanceDetail {
  const AttendanceDetail({
    required this.day,
    required this.studentId,
    required this.name,
    required this.slot,
    required this.status,
    this.note,
  });

  final String day;
  final int studentId;
  final String name;
  final String slot;
  final String status;
  final String? note;

  factory AttendanceDetail.fromJson(Map<String, dynamic> json) =>
      AttendanceDetail(
        day: json['day'] as String,
        studentId: (json['student_id'] as num).toInt(),
        name: json['name'] as String,
        slot: json['slot'] as String,
        status: json['status'] as String,
        note: json['note'] as String?,
      );
}

class AttendanceStats {
  const AttendanceStats({
    required this.month,
    required this.mode,
    required this.stats,
    required this.violations,
    required this.details,
  });

  final String month;
  final String mode;
  final List<AttendanceStatRow> stats;
  final List<AttendanceViolation> violations;
  final List<AttendanceDetail> details;

  factory AttendanceStats.fromJson(Map<String, dynamic> json) =>
      AttendanceStats(
        month: json['month'] as String,
        mode: json['mode'] as String? ?? 'day',
        stats: (json['stats'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  AttendanceStatRow.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
        violations: (json['violations'] as List<dynamic>? ?? const [])
            .map(
              (e) => AttendanceViolation.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
        details: (json['details'] as List<dynamic>? ?? const [])
            .map(
              (e) =>
                  AttendanceDetail.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
      );
}

/// 登记条目（PUT 请求体）。status='present' 表示出勤 → 服务端删除记录。
class AttendanceEntry {
  const AttendanceEntry({
    required this.studentId,
    required this.slot,
    required this.status,
    this.note,
  });

  final int studentId;
  final String slot;
  final String status;
  final String? note;
}

/// 可选状态（present 之外都落盘）。
const kAttendanceStatuses = ['present', 'leave', 'late', 'absent', 'violate'];
