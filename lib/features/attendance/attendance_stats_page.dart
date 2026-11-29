import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/dates.dart';
import '../attendance/attendance_repository.dart';
import '../class/models.dart';

/// 月度统计页：按天/按次口径切换 + 汇总表 + 违纪明细。
class AttendanceStatsPage extends ConsumerStatefulWidget {
  const AttendanceStatsPage({super.key});

  @override
  ConsumerState<AttendanceStatsPage> createState() =>
      _AttendanceStatsPageState();
}

class _AttendanceStatsPageState extends ConsumerState<AttendanceStatsPage> {
  String _mode = 'day';

  @override
  Widget build(BuildContext context) {
    final month = monthString();
    final stats = ref.watch(attendanceStatsProvider(_mode));

    return Scaffold(
      appBar: AppBar(title: Text('月度统计 · $month')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(attendanceStatsProvider(_mode)),
        child: stats.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('加载失败：$e')),
          data: (data) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              M3ESegmentedButton<String>(
                segments: const [
                  M3ESegment(value: 'day', label: '按天去重'),
                  M3ESegment(value: 'time', label: '按次计'),
                ],
                selected: {_mode},
                onSelectionChanged: (sel) {
                  if (sel.isNotEmpty) setState(() => _mode = sel.first);
                },
              ),
              const SizedBox(height: 12),
              M3ECard(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            flex: 3,
                            child: Text(
                              '学生',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          for (final h in const [
                            '请假',
                            '迟到',
                            '旷课',
                            '违纪',
                            '合计',
                          ])
                            Expanded(
                              child: Text(
                                h,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const Divider(height: 16),
                      for (final s in data.stats)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text('${s.seq}. ${s.name}'),
                              ),
                              for (final v in [
                                s.leave,
                                s.late,
                                s.absent,
                                s.violate,
                                s.total,
                              ])
                                Expanded(
                                  child: Text(
                                    v == 0 ? '·' : '$v',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: v == 0
                                          ? Theme.of(context)
                                              .colorScheme
                                              .outline
                                          : (s.total > 0 && v == s.total)
                                          ? Theme.of(context).colorScheme.error
                                          : null,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '违纪明细（${data.violations.length}）',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (data.violations.isEmpty)
                Text(
                  '本月无违纪',
                  style: TextStyle(color: Theme.of(context).colorScheme.outline),
                )
              else
                M3ECard(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        for (final v in data.violations)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Text(v.day.substring(5)),
                            title: Text(
                              '${v.name} · ${kSlotLabels[v.slot] ?? v.slot}',
                            ),
                            subtitle:
                                v.note == null || v.note!.isEmpty
                                    ? null
                                    : Text(v.note!),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Text(
                '逐条明细（${data.details.length}）',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (data.details.isEmpty)
                Text(
                  '本月无异常记录',
                  style: TextStyle(color: Theme.of(context).colorScheme.outline),
                )
              else
                M3ECard(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        for (final d in data.details)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Text(d.day.substring(5)),
                            title: Text(
                              '${d.name} · ${kSlotLabels[d.slot] ?? d.slot} · ${kStatusLabels[d.status] ?? d.status}',
                            ),
                            subtitle:
                                d.note == null || d.note!.isEmpty
                                    ? null
                                    : Text(d.note!),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
