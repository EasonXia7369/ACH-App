import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'ai_models.dart';
import 'ai_repository.dart';

/// 历次趋势：总分均分条形 + 逐生总分轨迹。
class TrendPage extends ConsumerWidget {
  const TrendPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trends = ref.watch(examTrendsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('历次趋势')),
      body: trends.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (t) {
          final series = t.series;
          final maxAvg = series.isEmpty
              ? 1
              : (series
                      .map((s) => s.totalAvg ?? 0)
                      .reduce((a, b) => a > b ? a : b))
                  .clamp(1, 10000)
                  .toDouble();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text('总分均分走势', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              if (series.isEmpty)
                Text(
                  '暂无考试数据',
                  style: TextStyle(color: Theme.of(context).colorScheme.outline),
                )
              else
                M3ECard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final s in series)
                          Expanded(
                            child: Tooltip(
                              message:
                                  '${s.name}\n均分 ${s.totalAvg == null ? '-' : s.totalAvg!.toStringAsFixed(1)}'
                                  '${s.totalFull == null ? '' : '/${s.totalFull}'}\n${s.day}',
                              child: Column(
                                children: [
                                  Text(
                                    s.totalAvg == null
                                        ? '-'
                                        : s.totalAvg!.toStringAsFixed(0),
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                  Container(
                                    height: 72 *
                                        ((s.totalAvg ?? 0) / (maxAvg == 0 ? 1 : maxAvg)),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary
                                          .withValues(alpha: 0.75),
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(4),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    s.name,
                                    style: Theme.of(context).textTheme.labelSmall,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text('学生总分轨迹', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final student in t.students)
                _StudentTrend(student: student),
            ],
          );
        },
      ),
    );
  }
}

class _StudentTrend extends StatelessWidget {
  const _StudentTrend({required this.student});

  final TrendStudent student;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${student.seq}. ${student.name}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final exam in student.exams)
                    Expanded(
                      child: Tooltip(
                        message: '${exam.name}（${exam.day}）',
                        child: Text(
                          exam.total == null ? '缺' : '${exam.total}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: exam.total == null
                                    ? Theme.of(context).colorScheme.outline
                                    : Theme.of(context).colorScheme.primary,
                              ),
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
