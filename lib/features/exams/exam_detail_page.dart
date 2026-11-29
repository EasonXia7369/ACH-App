import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/utils/dates.dart';
import '../class/class_providers.dart';
import 'exams_providers.dart';
import 'exams_repository.dart';
import 'models.dart';

/// 考试详情：科目统计 + 学生成绩 + 录分入口。
class ExamDetailPage extends ConsumerWidget {
  const ExamDetailPage({super.key, required this.examId});

  final int examId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(examDetailProvider(examId));

    return Scaffold(
      appBar: AppBar(title: const Text('考试详情')),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (d) {
          final stats = d.stats['总分'];
          final avg = stats == null ? '-' : stats.avg.toStringAsFixed(1);
          return RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(examDetailProvider(examId)),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  '${d.exam.name} · ${d.exam.day}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '全班均分（总分）：$avg · 按班级排名排序',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                M3EButton.icon(
                  onPressed: () => context
                      .push('/exams/detail/${d.exam.id}/entry')
                      .then((_) => ref.invalidate(examDetailProvider(examId))),
                  icon: const Icon(Icons.edit),
                  label: const Text('录分（全量替换）'),
                ),
                const SizedBox(height: 16),
                _StatsSection(stats: d.stats, subjects: d.exam.subjects),
                const SizedBox(height: 8),
                for (final s in d.students) _StudentCard(student: s),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatsSection extends StatelessWidget {
  const _StatsSection({required this.stats, required this.subjects});

  final Map<String, SubjectStats> stats;
  final List<ExamSubject> subjects;

  @override
  Widget build(BuildContext context) {
    final names = ['总分', for (final s in subjects) s.subject];
    final fulls = {'总分': null, for (final s in subjects) s.subject: s.full};

    return M3ECard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('统计', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            for (final name in names)
              if (stats[name] != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 52,
                        child: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '均分 ${stats[name]!.avg.toStringAsFixed(1)}'
                        '${fulls[name] == null ? '' : '/${fulls[name]}'}'
                        ' · 及格 ${(stats[name]!.passRate * 100).toStringAsFixed(0)}%'
                        ' · 优秀 ${(stats[name]!.excellentRate * 100).toStringAsFixed(0)}%'
                        '${stats[name]!.absent > 0 ? ' · 缺考 ${stats[name]!.absent}' : ''}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.student});

  final ExamStudent student;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: M3ECard(
        child: ListTile(
          leading: SizedBox(
            width: 32,
            child: Text(
              student.rank == null ? '-' : '${student.rank}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: colorScheme.primary,
                  ),
              textAlign: TextAlign.center,
            ),
          ),
          title: Text('${student.seq}. ${student.name}'),
          subtitle: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final e in student.scores.entries)
                M3EChip(
                  label: e.value == null
                      ? '${e.key} 缺考'
                      : '${e.key} ${e.value}',
                  type: e.value == null
                      ? M3EChipType.input
                      : M3EChipType.assist,
                ),
            ],
          ),
          trailing: Text(
            student.total == null ? '-' : '${student.total}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
    );
  }
}

/// 录分页：全量替换矩阵。
class ScoreEntryPage extends ConsumerStatefulWidget {
  const ScoreEntryPage({super.key, required this.examId});

  final int examId;

  @override
  ConsumerState<ScoreEntryPage> createState() => _ScoreEntryPageState();
}

class _ScoreEntryPageState extends ConsumerState<ScoreEntryPage> {
  final _cells = <int, Map<String, TextEditingController>>{};
  bool _busy = false;

  void _init(ExamDetail d) {
    if (_cells.isNotEmpty) return;
    for (final s in d.students.where((s) => s.active)) {
      _cells[s.id] = {
        for (final sub in d.exam.subjects)
          sub.subject: TextEditingController(
            text: s.scores[sub.subject] == null
                ? ''
                : '${s.scores[sub.subject]}',
          ),
      };
    }
  }

  @override
  void dispose() {
    for (final m in _cells.values) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _save(ExamDetail d) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认提交？'),
        content: const Text(
          '录分是全量替换：提交后会覆盖这场考试的全部成绩'
          '（留空的科目记为缺考）。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('提交'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    final rows = <ScoreRow>[
      for (final e in _cells.entries)
        ScoreRow(
          studentId: e.key,
          scores: {
            for (final entry in e.value.entries)
              entry.key: int.tryParse(entry.value.text.trim()),
          },
        ),
    ];
    try {
      await ref
          .read(examsRepositoryProvider)
          .saveScores(cls.id, d.exam.id, rows);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('成绩已保存')));
        Navigator.of(context).pop();
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('保存失败：${serverError(err)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(examDetailProvider(widget.examId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('录分'),
        actions: [
          switch (detail) {
            AsyncData(:final value) => TextButton(
                onPressed: _busy ? null : () => _save(value),
                child: const Text('保存'),
              ),
            _ => const SizedBox.shrink(),
          },
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (d) {
          _init(d);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                '${d.exam.name} · ${todayString() == d.exam.day ? '今日' : d.exam.day}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              for (final s in d.students.where((s) => s.active))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: M3ECard(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s.seq}. ${s.name}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final sub in d.exam.subjects)
                                SizedBox(
                                  width: 130,
                                  child: TextField(
                                    controller: _cells[s.id]![sub.subject],
                                    decoration: InputDecoration(
                                      isDense: true,
                                      labelText: '${sub.subject}/${sub.full}',
                                      border: const OutlineInputBorder(),
                                    ),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d{0,4}$'),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
