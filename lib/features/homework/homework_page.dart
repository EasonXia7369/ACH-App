import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/undo.dart';
import '../../core/utils/dates.dart';
import '../board/board_providers.dart';
import '../class/class_providers.dart';
import 'homework_providers.dart';
import 'homework_repository.dart';
import 'models.dart';

/// 作业页：布置（一天一科一条）+ 未交名单（同科可多项）。
class HomeworkPage extends ConsumerStatefulWidget {
  const HomeworkPage({super.key});

  @override
  ConsumerState<HomeworkPage> createState() => _HomeworkPageState();
}

class _HomeworkPageState extends ConsumerState<HomeworkPage> {
  DateTime _day = DateTime.now();
  final _taskControllers = <String, TextEditingController>{};
  final _dirty = <String>{};
  bool _busy = false;

  String get _dayStr => formatDate(_day);

  @override
  void dispose() {
    for (final c in _taskControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncControllers(HomeworkDayData data, List<String> subjects) {
    // 清掉已不存在的科目控制器
    for (final s in _taskControllers.keys.toList()) {
      if (!subjects.contains(s)) {
        _taskControllers.remove(s)!.dispose();
        _dirty.remove(s);
      }
    }
    for (final s in subjects) {
      if (!_taskControllers.containsKey(s)) {
        _taskControllers[s] =
            TextEditingController(text: data.contentOf(s) ?? '');
      }
    }
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _day = picked;
        for (final c in _taskControllers.values) {
          c.clear();
        }
        _dirty.clear();
      });
    }
  }

  void _shiftDay(int days) {
    setState(() {
      _day = _day.add(Duration(days: days));
      for (final c in _taskControllers.values) {
        c.clear();
      }
      _dirty.clear();
    });
  }

  Future<void> _saveTasks(List<String> subjects) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null || _dirty.isEmpty) return;
    setState(() => _busy = true);
    try {
      // 撤销快照：改动科目的旧内容（空串=清空）。
      final dataBefore = ref.read(homeworkDayProvider(_dayStr)).valueOrNull;
      final snapshot = <String, String>{
        for (final subject in _dirty)
          subject: dataBefore?.contentOf(subject) ?? '',
      };

      for (final subject in _dirty) {
        await ref.read(homeworkRepositoryProvider).putTask(
              cls.id,
              day: _dayStr,
              subject: subject,
              content: _taskControllers[subject]?.text.trim() ?? '',
            );
      }
      ref.read(undoManagerProvider.notifier).push(
            '$_dayStr · ${_dirty.join('、')} 布置内容',
            () async {
              for (final e in snapshot.entries) {
                await ref.read(homeworkRepositoryProvider).putTask(
                      cls.id,
                      day: _dayStr,
                      subject: e.key,
                      content: e.value,
                    );
              }
              ref.invalidate(homeworkDayProvider(_dayStr));
              ref.invalidate(boardDataProvider);
            },
            kind: 'homework',
          );
      ref.invalidate(homeworkDayProvider(_dayStr));
      ref.invalidate(boardDataProvider);
      if (mounted) {
        setState(() => _dirty.clear());
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('作业已保存')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editMissing(HwRecord record) async {
    final detail = ref.read(classDetailProvider).value;
    if (detail == null) return;
    final selected = record.missing.toSet();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          builder: (_, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${record.subject} · ${record.title ?? '第${record.itemNo}项'} · 未交 ${selected.length} 人',
                        style: Theme.of(sheetContext).textTheme.titleMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setSheetState(() => selected.clear()),
                      child: const Text('清空'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    for (final s in detail.students.where((s) => s.active))
                      CheckboxListTile(
                        value: selected.contains(s.id),
                        onChanged: (v) => setSheetState(() {
                          v == true
                              ? selected.add(s.id)
                              : selected.remove(s.id);
                        }),
                        title: Text('${s.seq}. ${s.name}'),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  bottom: 12 + MediaQuery.of(sheetContext).padding.bottom,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () =>
                        Navigator.of(sheetContext).pop(true),
                    icon: const Icon(Icons.save),
                    label: const Text('保存名单'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (saved != true) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      final oldMissing = List<int>.from(record.missing);
      await ref.read(homeworkRepositoryProvider).putRecord(
            cls.id,
            day: record.day,
            subject: record.subject,
            itemNo: record.itemNo,
            missing: selected.toList(),
          );
      ref.read(undoManagerProvider.notifier).push(
        '${record.subject} ${record.itemNo == 0 ? '' : '第${record.itemNo}项'} · 未交名单',
        () async {
          await ref.read(homeworkRepositoryProvider).putRecord(
                cls.id,
                day: record.day,
                subject: record.subject,
                itemNo: record.itemNo,
                missing: oldMissing,
              );
          ref.invalidate(homeworkDayProvider(record.day));
          ref.invalidate(boardDataProvider);
        },
        kind: 'homework',
      );
      ref.invalidate(homeworkDayProvider(_dayStr));
      ref.invalidate(boardDataProvider);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _addRecord() async {
    final cls = ref.read(currentClassProvider);
    final detail = ref.read(classDetailProvider).value;
    if (cls == null || detail == null || cls.subjects.isEmpty) return;

    final result = await showDialog<(String, int, String)>(
      context: context,
      builder: (dialogContext) {
        var subject = cls.subjects.first;
        var itemNo = 1;
        final title = TextEditingController();
        return AlertDialog(
          title: const Text('新增未交项'),
          content: StatefulBuilder(
            builder: (dialogContext, setState) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: subject,
                  decoration: const InputDecoration(labelText: '科目'),
                  items: [
                    for (final s in cls.subjects)
                      DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (v) => setState(() => subject = v ?? subject),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: itemNo,
                  decoration: const InputDecoration(labelText: '第几项'),
                  items: [
                    for (var i = 1; i <= 9; i++)
                      DropdownMenuItem(value: i, child: Text('第 $i 项')),
                  ],
                  onChanged: (v) => setState(() => itemNo = v ?? itemNo),
                ),
                const SizedBox(height: 12),
                M3ETextField(controller: title, label: '标题（可选）'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop((subject, itemNo, title.text.trim())),
              child: const Text('添加'),
            ),
          ],
        );
      },
    );
    if (result == null) return;

    final (subject, itemNo, title) = result;
    try {
      // 先建空名单再打开编辑器
      await ref.read(homeworkRepositoryProvider).putRecord(
            cls.id,
            day: _dayStr,
            subject: subject,
            itemNo: itemNo,
            missing: const [],
          );
      ref.read(undoManagerProvider.notifier).push(
        '新增未交项 · $subject 第$itemNo 项',
        () async {
          await ref.read(homeworkRepositoryProvider).deleteRecord(
                cls.id,
                day: _dayStr,
                subject: subject,
                itemNo: itemNo,
              );
          ref.invalidate(homeworkDayProvider(_dayStr));
        },
        kind: 'homework',
      );
      ref.invalidate(homeworkDayProvider(_dayStr));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final data = ref.read(homeworkDayProvider(_dayStr)).value;
      final record = data?.records.firstWhere(
        (r) => r.subject == subject && r.itemNo == itemNo,
      );
      if (record != null) {
        await _editMissing(record);
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('添加失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _deleteRecord(HwRecord record) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref.read(homeworkRepositoryProvider).deleteRecord(
            cls.id,
            day: record.day,
            subject: record.subject,
            itemNo: record.itemNo,
          );
      ref.read(undoManagerProvider.notifier).push(
        '删除未交项 · ${record.subject} ${record.itemNo == 0 ? '' : '第${record.itemNo}项'}',
        () async {
          // 软删后重建同名目名单（标题不回传，用原值写回）。
          await ref.read(homeworkRepositoryProvider).putRecord(
                cls.id,
                day: record.day,
                subject: record.subject,
                itemNo: record.itemNo,
                missing: record.missing,
              );
          ref.invalidate(homeworkDayProvider(record.day));
        },
        kind: 'homework',
      );
      ref.invalidate(homeworkDayProvider(_dayStr));
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('删除失败：${serverError(err)}')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cls = ref.watch(currentClassProvider);
    final data = ref.watch(homeworkDayProvider(_dayStr));
    final subjects = cls?.subjects ?? const <String>[];

    return Scaffold(
      appBar: AppBar(title: const Text('作业')),
      floatingActionButton: FloatingActionButton(
        onPressed: _addRecord,
        tooltip: '新增未交项',
        child: const Icon(Icons.playlist_add),
      ),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (d) {
          _syncControllers(d, subjects);
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(homeworkDayProvider(_dayStr)),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
              children: [
                _DateBar(dayStr: _dayStr, onPick: _pickDay, onShift: _shiftDay),
                const SizedBox(height: 12),
                _Section(
                  icon: Icons.edit_note,
                  title: '作业布置',
                  trailing: _dirty.isEmpty
                      ? null
                      : TextButton(
                          onPressed: _busy ? null : () => _saveTasks(subjects),
                          child: Text(_busy ? '保存中…' : '保存'),
                        ),
                  child: subjects.isEmpty
                      ? const Text('班级未配置科目')
                      : Column(
                          children: [
                            for (final subject in subjects)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TextField(
                                  controller: _taskControllers[subject],
                                  minLines: 1,
                                  maxLines: 4,
                                  decoration: InputDecoration(
                                    labelText: subject,
                                    border: const OutlineInputBorder(),
                                  ),
                                  onChanged: (_) {
                                    // 只在「该科目首次变脏」时整页重建一次，
                                    // 后续击键不再触发 setState（否则逐键全页重建导致掉帧）。
                                    if (_dirty.add(subject) && mounted) {
                                      setState(() {});
                                    }
                                  },
                                ),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                _Section(
                  icon: Icons.fact_check,
                  title: '未交名单',
                  child: d.records.isEmpty
                      ? Text(
                          '没有未交记录',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.outline,
                              ),
                        )
                      : Column(
                          children: [
                            for (final r in d.records)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  r.missing.isEmpty
                                      ? Icons.check_circle
                                      : Icons.error_outline,
                                  color: r.missing.isEmpty
                                      ? Colors.green.shade600
                                      : Theme.of(context).colorScheme.error,
                                ),
                                title: Text(
                                  '${r.subject}${r.itemNo == 0 ? '' : ' ①${r.itemNo}'}'
                                  '${(r.title ?? '').isEmpty ? '' : ' · ${r.title}'}',
                                ),
                                subtitle: Text(
                                  r.missing.isEmpty
                                      ? '全部交齐'
                                      : '未交 ${r.missing.length} 人',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () => _editMissing(r),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () => _deleteRecord(r),
                                    ),
                                  ],
                                ),
                                onTap: () => _editMissing(r),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DateBar extends StatelessWidget {
  const _DateBar({
    required this.dayStr,
    required this.onPick,
    required this.onShift,
  });

  final String dayStr;
  final VoidCallback onPick;
  final void Function(int) onShift;

  @override
  Widget build(BuildContext context) {
    const weekdayNames = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final weekday = weekdayNames[DateTime.parse(dayStr).weekday - 1];
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onShift(-1),
        ),
        Expanded(
          child: InkWell(
            onTap: onPick,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Center(
                child: Text(
                  '$dayStr $weekday',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () => onShift(1),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return M3ECard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                ?trailing,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}
