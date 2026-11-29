import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_repository.dart';
import 'models.dart';

/// 年级汇总：选年级 → 各班出勤对比 + 当日作业。
class GradesSummaryPage extends ConsumerWidget {
  const GradesSummaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grades = ref.watch(gradesMineProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('年级汇总')),
      body: grades.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('没有可查看的年级（需要年级主任或管理员）'));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              for (final grade in list) _GradeSection(grade: grade),
            ],
          );
        },
      ),
    );
  }
}

class _GradeSection extends ConsumerWidget {
  const _GradeSection({required this.grade});

  final GradeInfo grade;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(gradeSummaryProvider(grade.id));

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${grade.name}（${grade.classCount} 个班）',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          summary.when(
            loading: () => const LinearProgressIndicator(minHeight: 2),
            error: (e, _) => Text(
              '加载失败：$e',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            data: (classes) => Column(
              children: [
                for (final c in classes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: M3ECard(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    c.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                ),
                                Text(
                                  '${c.present}/${c.studentCount} 实到',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                ),
                              ],
                            ),
                            Text(
                              '${c.teacherName ?? '未设班主任'}'
                              ' · 请假 ${c.leave} 迟到 ${c.late}'
                              ' 旷课 ${c.absent} 违纪 ${c.violate}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (c.tasks.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              for (final t in c.tasks)
                                Text(
                                  '作业 ${t['subject'] ?? ''}：${t['content'] ?? ''}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        fontStyle: FontStyle.italic,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
