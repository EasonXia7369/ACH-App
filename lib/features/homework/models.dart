import '../../core/api/json.dart';
// 作业域模型。「作业布置」一天一科一条内容；「未交名单」同科同天可有 0~9 号多项。

class HwRecord {
  const HwRecord({
    required this.day,
    required this.subject,
    required this.itemNo,
    this.title,
    required this.missing,
    this.deleted = false,
  });

  final String day;
  final String subject;

  /// 0 = 旧数据「这一科的作业」；1-9 = 各项独立名单
  final int itemNo;
  final String? title;

  /// 未交学生 id 列表
  final List<int> missing;
  final bool deleted;

  factory HwRecord.fromJson(Map<String, dynamic> json) => HwRecord(
        day: json['day'] as String,
        subject: json['subject'] as String,
        itemNo: (json['item_no'] as num?)?.toInt() ?? 0,
        title: json['title'] as String?,
        missing: (json['missing'] as List<dynamic>? ?? const [])
            .map((e) => (e as num).toInt())
            .toList(),
        deleted: jsonBool(json['deleted']) ?? false,
      );
}
