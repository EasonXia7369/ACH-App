import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../class/class_providers.dart';
import 'exams_repository.dart';
import 'exams_providers.dart';
import 'models.dart';

/// 成绩页：考试列表 + 新建。
class ExamsPage extends ConsumerWidget {
  const ExamsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = ref.watch(examsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('成绩'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '新建考试',
            onPressed: () => _showCreateDialog(context, ref),
          ),
        ],
      ),
      body: exams.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (list) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(examsProvider),
          child: list.isEmpty
              ? ListView(
                  children: const [
                    SizedBox(height: 120),
                    Center(child: Text('还没有考试，点右上角新建')),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final e = list[i];
                    return M3ECard(
                      onPressed: () => context.push('/exams/detail/${e.id}'),
                      child: ListTile(
                        title: Text(e.name),
                        subtitle: Text(
                          '${e.day} · ${e.subjects.map((s) => s.subject).join(' / ')}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _confirmDelete(context, ref, e),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Exam exam,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除「${exam.name}」？'),
        content: const Text('考试及其全部成绩记录将一并删除，无法恢复。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref.read(examsRepositoryProvider).delete(cls.id, exam.id);
      ref.invalidate(examsProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('删除失败：$err')));
      }
    }
  }

  Future<void> _showCreateDialog(BuildContext context, WidgetRef ref) async {
    final name = TextEditingController();
    final rows = <(TextEditingController, TextEditingController)>[
      (TextEditingController(), TextEditingController()),
    ];
    DateTime? day;

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: const Text('新建考试'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                M3ETextField(controller: name, label: '考试名称（如：期中考试）'),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(
                      context: dialogContext,
                      initialDate: day ?? now,
                      firstDate: DateTime(now.year - 1),
                      lastDate: DateTime(now.year + 1),
                    );
                    if (picked != null) setState(() => day = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: '考试日期',
                      border: OutlineInputBorder(),
                    ),
                    child: Text(
                      day == null
                          ? '选择日期'
                          : '${day!.year}-${day!.month.toString().padLeft(2, '0')}-${day!.day.toString().padLeft(2, '0')}',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final (i, row) in rows.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: M3ETextField(
                            controller: row.$1,
                            label: '科目 ${i + 1}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 90,
                          child: M3ETextField(
                            controller: row.$2,
                            label: '满分',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: rows.length <= 1
                              ? null
                              : () => setState(() {
                                    final r = rows.removeAt(i);
                                    r.$1.dispose();
                                    r.$2.dispose();
                                  }),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      rows.add((TextEditingController(), TextEditingController()));
                    }),
                    icon: const Icon(Icons.add),
                    label: const Text('加科目'),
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
              child: const Text('创建'),
            ),
          ],
        ),
      ),
    );
    if (created != true || !context.mounted) return;

    final subjects = <ExamSubject>[];
    for (final (nameCtrl, fullCtrl) in rows) {
      final subject = nameCtrl.text.trim();
      final full = int.tryParse(fullCtrl.text.trim());
      if (subject.isNotEmpty && full != null && full > 0) {
        subjects.add(ExamSubject(subject: subject, full: full));
      }
    }
    final examName = name.text.trim();
    if (examName.isEmpty || day == null || subjects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('名称、日期、科目满分都要填好')),
      );
      return;
    }

    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref.read(examsRepositoryProvider).create(
            cls.id,
            name: examName,
            day: '${day!.year}-${day!.month.toString().padLeft(2, '0')}-${day!.day.toString().padLeft(2, '0')}',
            subjects: subjects,
          );
      ref.invalidate(examsProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('创建失败：$err')));
      }
    }
  }
}
