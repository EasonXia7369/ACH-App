import 'dart:ui' show FontFeature;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/undo.dart';
import '../../core/utils/dates.dart';
import '../class/class_providers.dart';
import 'ai_models.dart';
import 'ai_repository.dart';
import 'exams_providers.dart';
import 'exams_repository.dart';
import 'models.dart';

/// 考试详情：科目统计 + 学生成绩 + 录分入口 + AI 总结/逐生点评。
class ExamDetailPage extends ConsumerWidget {
  const ExamDetailPage({super.key, required this.examId});

  final int examId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(examDetailProvider(examId));
    final aiStatus = ref.watch(aiStatusProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('考试详情'),
        actions: [
          switch (detail) {
            AsyncData(:final value) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.trending_up),
                    tooltip: '历次趋势',
                    onPressed: () => context.push('/exams/trend'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_note),
                    tooltip: '录分',
                    onPressed: () => context
                        .push('/exams/detail/${value.exam.id}/entry')
                        .then((_) => ref.invalidate(examDetailProvider(examId))),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: '编辑考试',
                    onPressed: () => _editExam(context, ref, value),
                  ),
                ],
              ),
            _ => const SizedBox.shrink(),
          },
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (d) {
          final stats = d.stats['总分'];
          final avg = stats == null ? '-' : stats.avg.toStringAsFixed(1);
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(examDetailProvider(examId));
              ref.invalidate(examAiSummaryProvider(examId));
            },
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
                if (aiStatus.value == true)
                  _AiSummaryCard(examId: examId),
                _StatsSection(stats: d.stats, subjects: d.exam.subjects),
                const SizedBox(height: 8),
                for (final s in d.students)
                  _StudentCard(student: s, examId: examId),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _editExam(
    BuildContext context,
    WidgetRef ref,
    ExamDetail d,
  ) async {
    final nameCtrl = TextEditingController(text: d.exam.name);
    DateTime day = DateTime.parse(d.exam.day);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: const Text('编辑考试'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              M3ETextField(controller: nameCtrl, label: '考试名称'),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: dialogContext,
                    initialDate: day,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) setState(() => day = picked);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: '考试日期'),
                  child: Text(formatDate(day)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref
          .read(examsRepositoryProvider)
          .update(cls.id, d.exam.id, name: nameCtrl.text.trim(), day: formatDate(day));
      ref.invalidate(examsProvider);
      ref.invalidate(examDetailProvider(examId));
      ref.invalidate(examTrendsProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    }
  }
}

/// AI 考试总结卡：缓存内容 + 生成/重生成。
class _AiSummaryCard extends ConsumerStatefulWidget {
  const _AiSummaryCard({required this.examId});

  final int examId;

  @override
  ConsumerState<_AiSummaryCard> createState() => _AiSummaryCardState();
}

class _AiSummaryCardState extends ConsumerState<_AiSummaryCard> {
  bool _busy = false;

  Future<void> _generate(ExamSummaryData? existing) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(aiRepositoryProvider).generateExamSummary(
            ref.read(currentClassProvider)!.id,
            widget.examId,
            force: existing != null,
          );
      ref.invalidate(examAiSummaryProvider(widget.examId));
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('生成失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(examAiSummaryProvider(widget.examId));
    final data = summary.value;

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
                  Text('AI 考试总结', style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  TextButton(
                    onPressed:
                        _busy ? null : () => _generate(data),
                    child: Text(
                      _busy ? '生成中…' : (data == null ? '生成' : '重新生成'),
                    ),
                  ),
                ],
              ),
              summary.isLoading
                  ? const LinearProgressIndicator(minHeight: 2)
                  : data == null
                      ? Text(
                          '尚未生成总结',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(data.overall),
                            if (data.strengths.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('优势：${data.strengths.join('；')}',
                                  style: Theme.of(context).textTheme.bodySmall),
                            ],
                            if (data.weaknesses.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('短板：${data.weaknesses.join('；')}',
                                  style: Theme.of(context).textTheme.bodySmall),
                            ],
                            if (data.attention.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              for (final a in data.attention)
                                Text(
                                  '关注 ${a.name}：${a.reason}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                            if (data.actions.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('建议：${data.actions.join('；')}',
                                  style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ],
                        ),
            ],
          ),
        ),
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
    final fulls = <String, int?>{'总分': null, for (final s in subjects) s.subject: s.full};
    // 条形占比基准：总分用全场最大满分，各科用各自满分。
    final maxFull = subjects.isEmpty
        ? 100
        : subjects.map((s) => s.full).reduce((a, b) => a > b ? a : b);

    return M3ECard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('科目表现', style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text(
                  '均分占比 · 及格 / 优秀',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final name in names)
              if (stats[name] != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 46,
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${stats[name]!.avg.toStringAsFixed(1)}'
                              '${fulls[name] == null ? '' : '/${fulls[name]}'}'
                              ' · 及格 ${stats[name]!.passRate.toStringAsFixed(0)}%'
                              '${stats[name]!.absent > 0 ? ' · 缺考 ${stats[name]!.absent}' : ''}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ((stats[name]!.avg /
                                      (fulls[name] ?? maxFull)))
                                  .clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor:
                              Theme.of(context).colorScheme.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation(
                            Theme.of(context).colorScheme.primary,
                          ),
                        ),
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
  const _StudentCard({required this.student, required this.examId});

  final ExamStudent student;
  final int examId;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final subjectChips = <String>[];
    for (final e in student.scores.entries) {
      subjectChips.add(e.value == null ? '${e.key} 缺' : '${e.key} ${e.value}');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 名次徽章
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      student.rank == null ? '-' : '${student.rank}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary.withValues(alpha: .9),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${student.seq}. ${student.name}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${subjectChips.take(3).join(' · ')}'
                          '${subjectChips.length > 3 ? ' …' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  // 总分大数字
                  Text(
                    student.total == null ? '-' : '${student.total}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  GestureDetector(
                    onTap: () => _showComment(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'AI 点评',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.primary.withValues(alpha: .9),
                        ),
                      ),
                    ),
                  ),
                  for (final c in subjectChips)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: colorScheme.outlineVariant),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        c,
                        style: Theme.of(context).textTheme.labelSmall,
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

  Future<void> _showComment(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _CommentSheet(
        examId: examId,
        student: student,
      ),
    );
  }
}

/// 逐生点评：查看 / AI 生成 / 手动编辑。
class _CommentSheet extends ConsumerStatefulWidget {
  const _CommentSheet({required this.examId, required this.student});

  final int examId;
  final ExamStudent student;

  @override
  ConsumerState<_CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends ConsumerState<_CommentSheet> {
  final _editCtrl = TextEditingController();
  bool _editing = false;
  bool _busy = false;

  @override
  void dispose() {
    _editCtrl.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_busy) return;
    setState(() => _busy = true);
    final comments =
        ref.read(examCommentsProvider(widget.examId)).value;
    final existing = comments
        ?.where((c) => c.studentId == widget.student.id)
        .firstOrNull;
    try {
      await ref.read(aiRepositoryProvider).generateComment(
            ref.read(currentClassProvider)!.id,
            widget.examId,
            studentId: widget.student.id,
            force: existing != null,
          );
      ref.invalidate(examCommentsProvider(widget.examId));
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('生成失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveManual() async {
    final text = _editCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(aiRepositoryProvider).updateComment(
            ref.read(currentClassProvider)!.id,
            widget.examId,
            studentId: widget.student.id,
            text: text,
          );
      ref.invalidate(examCommentsProvider(widget.examId));
      if (mounted) setState(() => _editing = false);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = ref.watch(examCommentsProvider(widget.examId));
    final existing = comments.value
        ?.where((c) => c.studentId == widget.student.id)
        .firstOrNull;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (_, scrollController) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Text(
                  '${widget.student.name} · AI 点评',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _editing = !_editing;
                            _editCtrl.text = existing?.text ?? '';
                          }),
                  child: Text(_editing ? '取消编辑' : '手动编辑'),
                ),
                TextButton(
                  onPressed: _busy ? null : _generate,
                  child: Text(
                    _busy
                        ? '生成中…'
                        : (existing == null ? 'AI 生成' : '重新生成'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 8),
            if (_editing)
              TextField(
                controller: _editCtrl,
                minLines: 4,
                maxLines: 10,
                maxLength: 600,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '面向家长的点评文字（≤600 字）',
                ),
              )
            else
              Text(
                existing?.text ?? '还没有点评，点右上角「AI 生成」。',
                style: existing == null
                    ? TextStyle(color: Theme.of(context).colorScheme.outline)
                    : null,
              ),
            if (_editing) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _saveManual,
                icon: const Icon(Icons.save),
                label: const Text('保存点评'),
              ),
            ],
          ],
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
  /// studentId → subject → (分数, 班名, 校名) 控制器三元组。
  final _cells =
      <int, Map<String, (TextEditingController, TextEditingController, TextEditingController)>>{};
  bool _busy = false;

  void _init(ExamDetail d) {
    if (_cells.isNotEmpty) return;
    for (final s in d.students.where((s) => s.active)) {
      _cells[s.id] = {
        for (final sub in d.exam.subjects)
          sub.subject: (
            TextEditingController(
              text: s.scores[sub.subject] == null
                  ? ''
                  : '${s.scores[sub.subject]}',
            ),
            TextEditingController(
              text: '${s.ranks[sub.subject]?['class'] ?? ''}',
            ),
            TextEditingController(
              text: '${s.ranks[sub.subject]?['school'] ?? ''}',
            ),
          ),
      };
    }
  }

  /// AI 粘贴导入：解析成绩单文本 → 核对 → 回填单元格（含排名，不自动提交）。
  Future<void> _aiImport(ExamDetail d) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('AI 智能导入'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '粘贴原始成绩单文本（Excel/表格文字均可），AI 解析后按姓名匹配学生；'
                '含班名/校名排名的列会一并回填。',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ctrl,
                minLines: 6,
                maxLines: 12,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '姓名 语文 数学 英语 …\n张三 92 88 95',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('解析'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final text = ctrl.text.trim();
    if (text.isEmpty) return;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final result = await ref
          .read(aiRepositoryProvider)
          .importParse(ref.read(currentClassProvider)!.id, d.exam.id, text);
      if (!mounted) return;
      final applied = await _previewImport(result);
      if (applied) {
        final byId = <int, ImportRow>{
          for (final r in result.rows)
            if (r.studentId != null) r.studentId!: r,
        };
        setState(() {
          for (final e in _cells.entries) {
            final row = byId[e.key];
            if (row == null) continue;
            for (final sub in d.exam.subjects) {
              final cell = e.value[sub.subject];
              if (cell == null) continue;
              final score = row.scores[sub.subject];
              cell.$1.text = score == null ? '' : '$score';
              final classRank = row.classRanks[sub.subject];
              cell.$2.text = classRank == null ? '' : '$classRank';
              final schoolRank = row.schoolRanks[sub.subject];
              cell.$3.text = schoolRank == null ? '' : '$schoolRank';
            }
          }
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '已回填 ${result.totalMatched}/${result.totalRows} 行，检查后手动保存',
              ),
            ),
          );
        }
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('解析失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _previewImport(ImportParseResult result) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              '解析结果：匹配 ${result.totalMatched}/${result.totalRows}',
            ),
            content: SizedBox(
              width: 420,
              height: 320,
              child: ListView(
                children: [
                  for (final row in result.rows)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        row.matched
                            ? Icons.check_circle_outline
                            : Icons.help_outline,
                        color: row.matched
                            ? Colors.green.shade600
                            : Colors.orange.shade600,
                      ),
                      title: Text(row.name),
                      subtitle: Text(
                        result.subjects
                            .map((s) => '$s:${row.scores[s] ?? '缺'}')
                            .join(' '),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('放弃'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('回填到表格'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  void dispose() {
    for (final m in _cells.values) {
      for (final triple in m.values) {
        triple.$1.dispose();
        triple.$2.dispose();
        triple.$3.dispose();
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
          '（留空的科目记为缺考；排名留空则不写）。',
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
              entry.key: int.tryParse(entry.value.$1.text.trim()),
          },
          classRanks: {
            for (final entry in e.value.entries)
              entry.key: int.tryParse(entry.value.$2.text.trim()),
          },
          schoolRanks: {
            for (final entry in e.value.entries)
              entry.key: int.tryParse(entry.value.$3.text.trim()),
          },
        ),
    ];
    try {
      // 撤销快照：保存前的完整旧分数矩阵（含排名）。
      final oldRows = <ScoreRow>[
        for (final s in d.students)
          ScoreRow(
            studentId: s.id,
            scores: {
              for (final sub in d.exam.subjects) sub.subject: s.scores[sub.subject],
            },
            classRanks: {
              for (final sub in d.exam.subjects)
                sub.subject: s.ranks[sub.subject]?['class'],
            },
            schoolRanks: {
              for (final sub in d.exam.subjects)
                sub.subject: s.ranks[sub.subject]?['school'],
            },
          ),
      ];
      await ref
          .read(examsRepositoryProvider)
          .saveScores(cls.id, d.exam.id, rows);
      ref.read(undoManagerProvider.notifier).push(
            '${d.exam.name} · 录分',
            () async {
              await ref
                  .read(examsRepositoryProvider)
                  .saveScores(cls.id, d.exam.id, oldRows);
              ref.invalidate(examDetailProvider(d.exam.id));
            },
            kind: 'exam',
          );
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
            AsyncData(:final value) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: _busy ? null : () => _aiImport(value),
                    child: const Text('AI 导入'),
                  ),
                  TextButton(
                    onPressed: _busy ? null : () => _save(value),
                    child: const Text('保存'),
                  ),
                ],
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
                '${d.exam.name} · ${d.exam.day} · 每科三格：分 / 班名 / 校名（排名可留空）',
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
                          for (final sub in d.exam.subjects)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 52,
                                    child: Text(
                                      sub.subject,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge,
                                    ),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller:
                                          _cells[s.id]![sub.subject]!.$1,
                                      decoration: InputDecoration(
                                        isDense: true,
                                        labelText: '分/${sub.full}',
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
                                  const SizedBox(width: 6),
                                  SizedBox(
                                    width: 74,
                                    child: TextField(
                                      controller:
                                          _cells[s.id]![sub.subject]!.$2,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        labelText: '班名',
                                        border: OutlineInputBorder(),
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
                                  const SizedBox(width: 6),
                                  SizedBox(
                                    width: 74,
                                    child: TextField(
                                      controller:
                                          _cells[s.id]![sub.subject]!.$3,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        labelText: '校名',
                                        border: OutlineInputBorder(),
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