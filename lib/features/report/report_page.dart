import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../class/class_providers.dart';
import '../class/models.dart';
import 'models.dart';
import 'report_providers.dart';
import 'report_repository.dart';

/// 周报/月报：数据聚合展示 + AI 总结 + 长图导出。
///
/// 长图导出 = RepaintBoundary 截图，导出恒定 2160px 宽（与 Web 端口径一致）。
class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key});

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  final _boundaryKey = GlobalKey();
  bool _generatingSummary = false;
  bool _exporting = false;

  Future<void> _generateSummary(ClassReport report) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null || _generatingSummary) return;
    setState(() => _generatingSummary = true);
    try {
      await ref.read(reportRepositoryProvider).generateSummary(
            cls.id,
            from: report.from,
            to: report.to,
            force: ref.read(reportSummaryProvider).value != null,
          );
      ref.invalidate(reportSummaryProvider);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('生成失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _generatingSummary = false);
    }
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final boundary = _boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      // 与 Web 端口径一致：导出恒定 2160px 宽。
      final ratio = 2160 / boundary.size.width;
      final image =
          await boundary.toImage(pixelRatio: ratio.clamp(0.1, 4.0));
      final bytes =
          (await image.toByteData(format: ui.ImageByteFormat.png))!
              .buffer
              .asUint8List();
      final dir = await getTemporaryDirectory();
      final range = ref.read(reportRangeProvider);
      final mode = ref.read(reportModeProvider);
      final cls = ref.read(currentClassProvider);
      final file = File(
        '${dir.path}/'
        '${mode == ReportMode.week ? '周报' : '月报'}'
        '_${cls?.name ?? ''}_${range.from}.png',
      );
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'image/png')]),
      );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('导出失败：$err')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(reportModeProvider);
    final masked = ref.watch(reportMaskedProvider);
    final range = ref.watch(reportRangeProvider);
    final report = ref.watch(classReportProvider);
    final summary = ref.watch(reportSummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(mode == ReportMode.week ? '周报' : '月报'),
        actions: [
          IconButton(
            icon: Icon(masked ? Icons.visibility_off : Icons.visibility),
            tooltip: masked ? '显示真名' : '姓名脱敏',
            onPressed: () =>
                ref.read(reportMaskedProvider.notifier).toggle(),
          ),
          IconButton(
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share),
            tooltip: '导出长图',
            onPressed: _export,
          ),
        ],
      ),
      body: report.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (r) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: M3ESegmentedButton<ReportMode>(
                      segments: const [
                        M3ESegment(value: ReportMode.week, label: '周报'),
                        M3ESegment(value: ReportMode.month, label: '月报'),
                      ],
                      selected: {mode},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) {
                          ref.read(reportModeProvider.notifier).set(sel.first);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  M3EButton.icon(
                    onPressed: _generatingSummary
                        ? null
                        : () => _generateSummary(r),
                    icon: _generatingSummary
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome),
                    label: Text(summary.value == null ? 'AI 总结' : '重生成'),
                    size: M3EButtonSize.sm,
                  ),
                ],
              ),
            ),
            Text(
              '${range.label} · 共 ${r.totalStudents} 人',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(classReportProvider);
                  ref.invalidate(reportSummaryProvider);
                },
                child: RepaintBoundary(
                  key: _boundaryKey,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      _SummaryCard(summary: summary),
                      _DailyTrendCard(daily: r.daily),
                      _TableCard(
                        title: '考勤汇总（请假/迟到/旷课/违纪/合计）',
                        header: ['学生', '假', '迟', '旷', '违', '计'],
                        rows: [
                          for (final a in r.attendance)
                            [
                              masked ? maskName(a.name) : a.name,
                              if (a.leave > 0) '${a.leave}' else '·',
                              if (a.late > 0) '${a.late}' else '·',
                              if (a.absent > 0) '${a.absent}' else '·',
                              if (a.violate > 0) '${a.violate}' else '·',
                              if (a.total > 0) '${a.total}' else '·',
                            ],
                        ],
                      ),
                      _LeavesCard(leaves: r.leaves, masked: masked),
                      _HomeworkCard(homework: r.homework, masked: masked),
                      _TableCard(
                        title: '违纪明细',
                        header: ['日期', '学生', '时段', '备注'],
                        rows: [
                          for (final v in r.violations)
                            [
                              v.day.substring(5),
                              masked ? maskName(v.name) : v.name,
                              kSlotLabels[v.slot] ?? v.slot,
                              v.note ?? '',
                            ],
                        ],
                      ),
                      Text(
                        'Ark Class Hub 周报 · ${r.from} ~ ${r.to}',
                        style: Theme.of(context).textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends ConsumerWidget {
  const _SummaryCard({required this.summary});

  final AsyncValue<ReportSummary?> summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = summary.value?.text;
    if (text == null || text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text('AI 总结', style: Theme.of(context).textTheme.titleMedium),
                  if (summary.value?.cached == true) ...[
                    const SizedBox(width: 8),
                    Text(
                      '缓存',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(text),
            ],
          ),
        ),
      ),
    );
  }
}

/// 按日出勤趋势：简易条形（异常人次），无图表库。
class _DailyTrendCard extends StatelessWidget {
  const _DailyTrendCard({required this.daily});

  final List<ReportDaily> daily;

  @override
  Widget build(BuildContext context) {
    final abnormal = daily
        .map((d) => d.leave + d.late + d.absent + d.violate)
        .toList();
    final maxVal = abnormal.isEmpty ? 1 : abnormal.reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('出勤趋势（异常人次）', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              if (daily.isEmpty)
                Text(
                  '区间内无数据',
                  style: TextStyle(color: Theme.of(context).colorScheme.outline),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < daily.length; i++)
                      Expanded(
                        child: Tooltip(
                          message:
                              '${daily[i].day.substring(5)}\n'
                              '异常 ${abnormal[i]} · 出勤率 ${(daily[i].rate * 100).toStringAsFixed(0)}%',
                          child: Column(
                            children: [
                              Container(
                                height: 56 * (abnormal[i] / (maxVal == 0 ? 1 : maxVal)),
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                decoration: BoxDecoration(
                                  color: abnormal[i] == 0
                                      ? Colors.green.shade400
                                      : Theme.of(context).colorScheme.primary,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                daily[i].day.substring(8),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeavesCard extends StatelessWidget {
  const _LeavesCard({required this.leaves, required this.masked});

  final List<ReportLeave> leaves;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '请假（${leaves.length}）',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (leaves.isEmpty)
                Text(
                  '区间内无请假',
                  style: TextStyle(color: Theme.of(context).colorScheme.outline),
                )
              else
                for (final l in leaves)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '${masked ? maskName(l.name) : l.name}'
                      '  ${l.fromDay.substring(5)}~${l.toDay.substring(5)}'
                      '${l.reason == null || l.reason!.isEmpty ? '' : '  ${l.reason}'}',
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeworkCard extends StatelessWidget {
  const _HomeworkCard({required this.homework, required this.masked});

  final List<ReportHomework> homework;
  final bool masked;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('作业未交汇总', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (homework.isEmpty || homework.every((h) => h.count == 0))
                Text(
                  '区间内无未交记录',
                  style: TextStyle(color: Theme.of(context).colorScheme.outline),
                )
              else
                for (final h in homework)
                  if (h.count > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('${h.name}：${h.count} 次'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TableCard extends StatelessWidget {
  const _TableCard({required this.title, required this.header, required this.rows});

  final String title;
  final List<String> header;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final h in header)
                    Expanded(
                      child: Text(
                        h,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const Divider(height: 14),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      for (final cell in row)
                        Expanded(
                          child: Text(
                            cell,
                            style: Theme.of(context).textTheme.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
