/// 本地日期工具：服务端日期字段永远是 `YYYY-MM-DD` 本地语义串，不做时区换算。
String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

String todayString() => formatDate(DateTime.now());

String monthString() {
  final d = DateTime.now();
  return '${d.year}-${_two(d.month)}';
}

const kWeekdayNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
