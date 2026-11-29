import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../class/class_providers.dart';
import '../class/models.dart';
import 'students_repository.dart';

/// 学生管理：名单/学号/停用/身份证尾/批量导入。
class StudentsPage extends ConsumerWidget {
  const StudentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(classDetailProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('学生管理'),
        actions: [
          IconButton(
            icon: const Icon(Icons.playlist_add),
            tooltip: '批量导入',
            onPressed: () => _bulkImport(context, ref),
          ),
          IconButton(
            icon: const Icon(Icons.person_add),
            tooltip: '添加学生',
            onPressed: () => _addOne(context, ref),
          ),
        ],
      ),
      body: detail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (d) {
          final students = [...d.students]..sort((a, b) => a.seq - b.seq);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(classDetailProvider),
            child: students.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 120),
                      Center(child: Text('还没有学生，试试右上角导入名单')),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: students.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final s = students[i];
                      return M3ECard(
                        child: ListTile(
                          leading: Text(
                            '${s.seq}',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                          ),
                          title: Text(
                            s.name,
                            style: s.active
                                ? null
                                : TextStyle(
                                    decoration: TextDecoration.lineThrough,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outline,
                                  ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.badge_outlined),
                                tooltip: '学号/身份证尾',
                                onPressed: () =>
                                    _editIds(context, ref, s),
                              ),
                              PopupMenuButton<String>(
                                itemBuilder: (_) => [
                                  if (s.active)
                                    const PopupMenuItem(
                                      value: 'deactivate',
                                      child: Text('停用'),
                                    )
                                  else
                                    const PopupMenuItem(
                                      value: 'activate',
                                      child: Text('重新启用'),
                                    ),
                                  const PopupMenuItem(
                                    value: 'rename',
                                    child: Text('改名'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'unbind',
                                    child: Text('解绑家长'),
                                  ),
                                ],
                                onSelected: (v) => switch (v) {
                                  'deactivate' => _toggleActive(ref, s, false),
                                  'activate' => _toggleActive(ref, s, true),
                                  'rename' => _rename(context, ref, s),
                                  'unbind' => _unbind(context, ref, s),
                                  _ => null,
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }

  void _toggleActive(WidgetRef ref, StudentBrief s, bool active) {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    ref.read(studentsRepositoryProvider).update(
          cls.id,
          s.id,
          active: active,
        ).then((_) => ref.invalidate(classDetailProvider));
  }

  Future<void> _unbind(
    BuildContext context,
    WidgetRef ref,
    StudentBrief s,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('解绑 ${s.name} 的家长？'),
        content: const Text('该学生的全部家长令牌将被撤销，家长需重新绑定。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('解绑'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref
          .read(studentsRepositoryProvider)
          .unbindParents(cls.id, s.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已解绑')));
      }
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('解绑失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _rename(
    BuildContext context,
    WidgetRef ref,
    StudentBrief s,
  ) async {
    final ctrl = TextEditingController(text: s.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('改名：${s.name}'),
        content: M3ETextField(controller: ctrl, label: '新姓名'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref
          .read(studentsRepositoryProvider)
          .update(cls.id, s.id, name: ctrl.text.trim());
      ref.invalidate(classDetailProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('改名失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _addOne(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('添加学生'),
        content: M3ETextField(controller: ctrl, label: '姓名'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('添加'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final name = ctrl.text.trim();
    if (name.isEmpty) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref.read(studentsRepositoryProvider).add(cls.id, name);
      ref.invalidate(classDetailProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('添加失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _bulkImport(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('批量导入名单'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '每行一个姓名，粘贴后导入（同名自动跳过）。',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '张三\n李四\n王五',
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
            child: const Text('导入'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final names = ctrl.text
        .split(RegExp(r'[\n,，、]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (names.isEmpty) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      final (added, skipped) =
          await ref.read(studentsRepositoryProvider).bulkAdd(cls.id, names);
      ref.invalidate(classDetailProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '已导入 $added 人${skipped.isEmpty ? '' : '，跳过：${skipped.join('、')}'}',
            ),
          ),
        );
      }
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('导入失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _editIds(
    BuildContext context,
    WidgetRef ref,
    StudentBrief s,
  ) async {
    final detail = ref.read(classDetailProvider).value;
    final cls = ref.read(currentClassProvider);
    if (detail == null || cls == null) return;
    final noCtrl = TextEditingController();
    final tailCtrl = TextEditingController();
    // 现有学号回显在 placeholder；身份证尾服务端不回传明文，只能覆盖录入或清除。
    final current = detail.students.firstWhere((e) => e.id == s.id);
    final ok = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${s.name} · 编号信息'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            M3ETextField(
              controller: noCtrl,
              label: '学号（留空=不改）',
              placeholder: current.studentNo ?? '未设置',
            ),
            const SizedBox(height: 12),
            M3ETextField(
              controller: tailCtrl,
              label: '身份证后六位（家长绑定用）',
              keyboardType: TextInputType.text,
            ),
            const SizedBox(height: 6),
            Text(
              '仅在需要重新录入时填写；清除请置空并点下方按钮。',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  tailCtrl.text = '';
                  Navigator.of(dialogContext).pop('clear');
                },
                child: const Text('清除身份证尾'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('save'),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (ok == null) return;
    final repo = ref.read(studentsRepositoryProvider);
    try {
      final studentNo = noCtrl.text.trim();
      if (studentNo.isNotEmpty) {
        await repo.update(cls.id, s.id, studentNo: studentNo);
      }
      if (ok == 'save' && tailCtrl.text.trim().isNotEmpty) {
        final tail = tailCtrl.text.trim().toUpperCase();
        await repo.setIdTail(cls.id, s.id, tail);
      }
      if (ok == 'clear') {
        await repo.setIdTail(cls.id, s.id, null);
      }
      ref.invalidate(classDetailProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已保存')));
      }
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    }
  }
}
