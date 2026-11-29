// 请假域模型。

class Leave {
  const Leave({
    required this.id,
    required this.studentId,
    required this.name,
    required this.fromDay,
    required this.toDay,
    this.reason,
    required this.status,
    required this.createdAt,
    this.decidedByName,
  });

  final int id;
  final int studentId;
  final String name;
  final String fromDay;
  final String toDay;
  final String? reason;
  final String status; // pending / approved / rejected
  final String createdAt;
  final String? decidedByName;

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';

  factory Leave.fromJson(Map<String, dynamic> json) => Leave(
        id: (json['id'] as num).toInt(),
        studentId: (json['student_id'] as num).toInt(),
        name: json['name'] as String,
        fromDay: json['from_day'] as String,
        toDay: json['to_day'] as String,
        reason: json['reason'] as String?,
        status: json['status'] as String,
        createdAt: json['created_at'] as String? ?? '',
        decidedByName: json['decided_by_name'] as String?,
      );
}
