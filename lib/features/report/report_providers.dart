import 'package:characters/characters.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/dates.dart';
import '../class/class_providers.dart';
import 'models.dart';
import 'report_repository.dart';

/// 报告模式：周报（本周）或月报（本月）。
enum ReportMode { week, month }

class ReportRange {
  const ReportRange({required this.from, required this.to});

  final String from;
  final String to;

  String get label {
    final f = DateTime.parse(from);
    final t = DateTime.parse(to);
    return f == t ? from : '$from ~ $to';
  }
}

ReportRange rangeForMode(ReportMode mode) {
  final now = DateTime.now();
  if (mode == ReportMode.week) {
    final monday = now.subtract(Duration(days: now.weekday - 1));
    return ReportRange(from: formatDate(monday), to: formatDate(now));
  }
  return ReportRange(
    from: '${now.year}-${now.month.toString().padLeft(2, '0')}-01',
    to: formatDate(now),
  );
}

/// 当前报告模式。
class ReportModeNotifier extends Notifier<ReportMode> {
  @override
  ReportMode build() => ReportMode.week;

  void set(ReportMode mode) => state = mode;
}

final reportModeProvider =
    NotifierProvider<ReportModeNotifier, ReportMode>(ReportModeNotifier.new);

final reportRangeProvider = Provider<ReportRange>((ref) {
  return rangeForMode(ref.watch(reportModeProvider));
});

final classReportProvider = FutureProvider.autoDispose<ClassReport>((ref) {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  final range = ref.watch(reportRangeProvider);
  return ref
      .watch(reportRepositoryProvider)
      .collect(cls.id, range.from, range.to);
});

final reportSummaryProvider =
    FutureProvider.autoDispose<ReportSummary?>((ref) {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  final range = ref.watch(reportRangeProvider);
  return ref.watch(reportRepositoryProvider).summary(cls.id, range.from, range.to);
});

/// 是否隐藏姓名（脱敏：张三 → 张S）。
class ReportMasked extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final reportMaskedProvider =
    NotifierProvider<ReportMasked, bool>(ReportMasked.new);

String maskName(String name) {
  if (name.isEmpty) return name;
  return '${name.characters.first}S';
}
