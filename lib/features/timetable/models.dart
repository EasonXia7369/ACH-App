// 课程表域模型 + CSES v1 导入导出（与 Web 端 TimetableBoard 同格式）。

import 'package:yaml/yaml.dart';

class TimetableRow {
  const TimetableRow({
    required this.weekday,
    required this.period,
    required this.subject,
    this.teacher = '',
  });

  final int weekday;
  final int period;
  final String subject;
  final String teacher;

  factory TimetableRow.fromJson(Map<String, dynamic> json) => TimetableRow(
        weekday: (json['weekday'] as num).toInt(),
        period: (json['period'] as num).toInt(),
        subject: json['subject'] as String? ?? '',
        teacher: json['teacher'] as String? ?? '',
      );
}

const kMaxPeriod = 12;
const kWeekdayNamesCn = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

String _s(Object? v) => '$v'.trim();

String _clip(String v, int max) =>
    v.substring(0, v.length.clamp(0, max));

/// 解析 CSES v1 YAML。period = classes 顺序（1 起），teacher 从 subjects 段映射。
/// 返回 (按天课程, 跳过的单双周课表名)。
({Map<int, List<TimetableRow>> days, List<String> skipped}) parseCses(
  String yamlText,
) {
  final doc = loadYaml(yamlText);
  final schedules = (doc as YamlMap?)?['schedules'];
  if (schedules is! YamlList || schedules.isEmpty) {
    throw const FormatException('文件里没有 schedules 段');
  }

  // subjects 段的 teacher 映射
  final teacherMap = <String, String>{};
  final subjects = (doc as YamlMap)['subjects'];
  if (subjects is YamlList) {
    for (final node in subjects) {
      if (node is YamlMap) {
        final name = _s(node['name']);
        final teacher = _s(node['teacher']);
        if (name.isNotEmpty && teacher.isNotEmpty) teacherMap[name] = teacher;
      }
    }
  }

  // 每个星期取一个 schedule（优先 all；odd/even 跳过）
  final byDay = <int, YamlMap>{};
  final skipped = <String>[];
  for (final node in schedules) {
    if (node is! YamlMap) continue;
    final day = int.tryParse(_s(node['enable_day']));
    if (day == null || day < 1 || day > 7) continue;
    final weeks = _s(node['weeks'] ?? 'all');
    if (weeks != 'all') {
      skipped.add('${_s(node['name'] ?? day)}（${weeks == 'odd' ? '单周' : '双周'}）');
      continue;
    }
    byDay.putIfAbsent(day, () => node);
  }
  if (byDay.isEmpty) {
    throw const FormatException('没有可导入的课表（全部是单/双周课表，暂不支持）');
  }

  final days = <int, List<TimetableRow>>{};
  for (final entry in byDay.entries) {
    final classes = entry.value['classes'];
    if (classes is! YamlList) continue;
    final rows = <TimetableRow>[];
    for (final node in classes) {
      if (rows.length >= kMaxPeriod) break;
      if (node is! YamlMap) continue;
      final subject = _s(node['subject']);
      if (subject.isEmpty) continue;
      rows.add(
        TimetableRow(
          weekday: entry.key,
          period: rows.length + 1,
          subject: _clip(subject, 8),
          teacher: _clip(teacherMap[subject] ?? '', 12),
        ),
      );
    }
    if (rows.isNotEmpty) days[entry.key] = rows;
  }
  return (days: days, skipped: skipped);
}

/// 生成 CSES v1 YAML 文本（period → 时间：第 1 节 08:00 起，每节 40 分钟 + 10 分钟课间）。
String exportCses(List<TimetableRow> rowsAll) {
  if (rowsAll.isEmpty) throw const FormatException('课表为空，先保存课表再导出');

  final subjects = <String, String>{};
  for (final r in rowsAll) {
    if (r.subject.isEmpty) continue;
    subjects.putIfAbsent(r.subject, () => r.teacher);
  }

  String fmt(int min) =>
      '${(min ~/ 60).toString().padLeft(2, '0')}:${(min % 60).toString().padLeft(2, '0')}:00';
  ({String start, String end}) timeOf(int period) {
    final start = 8 * 60 + (period - 1) * 50;
    return (start: fmt(start), end: fmt(start + 40));
  }

  final buf = StringBuffer('# 班级中心导出 · CSES v1\n');
  buf.writeln('version: 1');
  buf.writeln('subjects:');
  subjects.forEach((name, teacher) {
    buf.writeln("  - name: '$name'");
    if (teacher.isNotEmpty) buf.writeln("    teacher: '$teacher'");
  });
  buf.writeln('schedules:');
  for (var wd = 1; wd <= 7; wd++) {
    final dayRows =
        rowsAll.where((r) => r.weekday == wd).toList()
          ..sort((a, b) => a.period - b.period);
    if (dayRows.isEmpty) continue;
    buf.writeln("  - name: 星期${kWeekdayNamesCn[wd - 1]}");
    buf.writeln('    enable_day: $wd');
    buf.writeln("    weeks: 'all'");
    buf.writeln('    classes:');
    for (final r in dayRows) {
      final t = timeOf(r.period);
      buf.writeln("      - subject: '${r.subject}'");
      buf.writeln("        start_time: '${t.start}'");
      buf.writeln("        end_time: '${t.end}'");
    }
  }
  return buf.toString();
}
