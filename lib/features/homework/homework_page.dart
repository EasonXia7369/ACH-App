import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/undo.dart';
import '../../core/utils/dates.dart';
import '../board/board_providers.dart';
import '../class/class_providers.dart';
import '../class/models.dart';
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
  String? _editingSubject;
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
        _editingSubject = null;
        for (final c in _taskControllers.values) {
          c.clear();
        }
        _dirty.clear();
      });
    }
  }

  Future<void> _saveTasks(List<String> subjects) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null || _dirty.isEmpty) return;
    setState(() => _busy = true);
    try {
      // 撤销快照：改动科目的旧内容（空串=清空）。
      final dataBefore = ref.read(homeworkDayProvider(_dayStr)).value;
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

  /// 科目布置行：未编辑时只读展示（点击进入编辑），编辑中显示输入框。
  Widget _subjectRow(String subject, HomeworkDayData data) {
    final isEditing = _editingSubject == subject;
    final original = data.contentOf(subject) ?? '';
    final subjectBadge = Container(
      width: 46,
      padding: const EdgeInsets.symmetric(vertical: 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        subject,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary.withValues(alpha: .9),
        ),
      ),
    );

    if (!isEditing) {
      final text = original.isEmpty ? '点击布置作业…' : original;
      return GestureDetector(
        onTap: () => setState(() => _editingSubject = subject),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            subjectBadge,
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: original.isEmpty
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        subjectBadge,
        const SizedBox(width: 9),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: .55),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextField(
              controller: _taskControllers[subject],
              minLines: 1,
              maxLines: 4,
              autofocus: true,
              style: const TextStyle(fontSize: 13.5, height: 1.45),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.all(10),
                border: InputBorder.none,
                hintText: '输入作业内容，留空保存即清空该科',
              ),
              onChanged: (v) {
                final changed = v.trim() != original.trim();
                final wasDirty = _dirty.contains(subject);
                if (changed && !wasDirty && mounted) setState(() => _dirty.add(subject));
                if (!changed && wasDirty && mounted) {
                  setState(() => _dirty.remove(subject));
                }
              },
              onSubmitted: (_) => setState(() => _editingSubject = null),
            ),
          ),
        ),
      ],
    );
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
                _WeekBar(
                  selected: _day,
                  onSelect: (d) => setState(() {
                    _day = d;
                    _editingSubject = null;
                    for (final c in _taskControllers.values) {
                      c.clear();
                    }
                    _dirty.clear();
                  }),
                  onPick: _pickDay,
                ),
                const SizedBox(height: 12),
                _Section(
                  icon: Icons.edit_note,
                  title: '作业布置',
                  trailing: _dirty.isEmpty
                      ? null
                      : TextButton(
                          onPressed: _busy ? null : () => _saveTasks(subjects),
                          child: Text(_busy ? '保存中…' : '保存 ${_dirty.length} 处修改'),
                        ),
                  child: subjects.isEmpty
                      ? const Text('班级未配置科目')
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final subject in subjects)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _subjectRow(subject, data.value ?? HomeworkDayData(day: _dayStr, tasks: [], records: [])),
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final r in d.records)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _RecordCard(
                                  record: r,
                                  students:
                                      ref.read(classDetailProvider).value?.students ?? const [],
                                  onEdit: () => _editMissing(r),
                                  onDelete: () => _deleteRecord(r),
                                ),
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


/// 周日期条：显示所选日期所在周的周一~周日，今天填充、选中描边。
class _WeekBar extends StatelessWidget {
  const _WeekBar({required this.selected, required this.onSelect, required this.onPick});

  final DateTime selected;
  final void Function(DateTime) onSelect;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final monday = selected.subtract(Duration(days: selected.weekday - 1));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _WeekDay(
                    day: monday.add(Duration(days: i)),
                    isToday: monday.add(Duration(days: i)) == today,
                    isSelected: monday.add(Duration(days: i)) == DateTime(selected.year, selected.month, selected.day),
                    onTap: () => onSelect(monday.add(Duration(days: i))),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.calendar_month_outlined, size: 20),
          tooltip: '自选日期',
          onPressed: onPick,
        ),
      ],
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({
    required this.day,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime day;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const names = ['一', '二', '三', '四', '五', '六', '日'];
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          color: isToday ? colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: isSelected && !isToday
              ? Border.all(color: colorScheme.primary, width: 1.6)
              : null,
        ),
        child: Column(
          children: [
            Text(
              names[day.weekday - 1],
              style: TextStyle(
                fontSize: 10.5,
                color: isToday ? Colors.white.withValues(alpha: .85) : colorScheme.outline,
              ),
            ),
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
                color: isToday ? Colors.white : colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 未交名单卡：标题行 + 学生 chips（序号点 + 姓名），交齐转绿。
class _RecordCard extends StatelessWidget {
  const _RecordCard({
    required this.record,
    required this.students,
    required this.onEdit,
    required this.onDelete,
  });

  final HwRecord record;
  final List<StudentBrief> students;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final s in students) s.id: s};
    final missing = record.missing;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${record.subject}${record.itemNo == 0 ? '' : ' · 第${record.itemNo}项'}'
                '${(record.title ?? '').isEmpty ? '' : ' · ${record.title}'}',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                missing.isEmpty ? '已全部交齐' : '未交 ${missing.length} 人',
                style: TextStyle(
                  fontSize: 11,
                  fontFamily: 'monospace',
                  color: missing.isEmpty
                      ? Colors.green.shade600
                      : Theme.of(context).colorScheme.error,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 17),
                onPressed: onEdit,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline,
                  size: 17,
                  color: Theme.of(context).colorScheme.error,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (missing.isEmpty)
                _chip(
                  context,
                  icon: Icons.check_circle_outline,
                  label: '全部交齐',
                  color: Colors.green.shade600,
                )
              else
                for (final id in missing)
                  _chip(
                    context,
                    label:
                        '${byId[id]?.seq != null ? '${byId[id]!.seq}.' : '#'}${byId[id]?.name ?? '未知'}',
                    color: Theme.of(context).colorScheme.error,
                  ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(
    BuildContext context, {
    IconData? icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) Icon(icon, size: 12, color: color),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
