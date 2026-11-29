import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/undo.dart';
import '../../core/utils/dates.dart';
import '../board/board_providers.dart';
import '../class/class_providers.dart';
import '../class/models.dart';
import 'duty_providers.dart';
import 'duty_repository.dart';

/// 值日表：周视图 + 按天排班。
class DutyPage extends ConsumerWidget {
  const DutyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(selectedWeekProvider);
    final data = ref.watch(dutyWeekProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('值日表')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () {
                    ref.read(selectedWeekProvider.notifier).shift(-1);
                    ref.invalidate(dutyWeekProvider);
                  },
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      '${weekStartOf(week)} 起的一周'
                      '${weekStartOf(week) == weekStartOf(DateTime.now()) ? '（本周）' : ''}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () {
                    ref.read(selectedWeekProvider.notifier).shift(1);
                    ref.invalidate(dutyWeekProvider);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.today_outlined),
                  tooltip: '回到本周',
                  onPressed: () {
                    ref.read(selectedWeekProvider.notifier).backToCurrent();
                    ref.invalidate(dutyWeekProvider);
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: data.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('加载失败：$e')),
              data: (d) => RefreshIndicator(
                onRefresh: () async => ref.invalidate(dutyWeekProvider),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    for (var weekday = 1; weekday <= 7; weekday++)
                      _DayCard(
                        weekday: weekday,
                        day: mondayOf(week).add(Duration(days: weekday - 1)),
                        members: d.days[weekday] ?? const [],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCard extends ConsumerWidget {
  const _DayCard({
    required this.weekday,
    required this.day,
    required this.members,
  });

  final int weekday;
  final DateTime day;
  final List<DutyMember> members;

  static const _names = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isToday = formatDate(day) == formatDate(DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: M3ECard(
        onPressed: () => _edit(context, ref),
        child: ListTile(
          leading: Text(
            '${_names[weekday - 1]}\n${formatDate(day).substring(5)}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: isToday ? Theme.of(context).colorScheme.primary : null,
                  height: 1.3,
                ),
          ),
          title: members.isEmpty
              ? Text(
                  '未排班（点击编辑）',
                  style: TextStyle(color: Theme.of(context).colorScheme.outline),
                )
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final m in members)
                      M3EChip(
                        label: m.role == null || m.role!.isEmpty
                            ? m.name
                            : '${m.name}·${m.role}',
                      ),
                  ],
                ),
          trailing: const Icon(Icons.edit_outlined, size: 18),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final detail = ref.read(classDetailProvider).value;
    if (detail == null) return;
    final students = detail.students.where((s) => s.active).toList();
    final selected = <int>{for (final m in members) m.studentId};
    // 角色输入：每个学生一个可选文本（扫地/倒垃圾等），空=无角色。
    final roleCtrls = <int, TextEditingController>{
      for (final s in students)
        s.id: TextEditingController(
          text: members
              .where((m) => m.studentId == s.id)
              .map((m) => m.role ?? '')
              .firstOrNull
              ?.trim() ??
          '',
        ),
    };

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
                        '${_names[weekday - 1]}（${formatDate(day).substring(5)}）排班 · ${selected.length} 人',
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
                    for (final s in students) ...[
                      CheckboxListTile(
                        value: selected.contains(s.id),
                        onChanged: (v) => setSheetState(() {
                          v == true ? selected.add(s.id) : selected.remove(s.id);
                        }),
                        title: Text('${s.seq}. ${s.name}'),
                      ),
                      if (selected.contains(s.id))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(48, 0, 16, 8),
                          child: TextField(
                            controller: roleCtrls[s.id],
                            decoration: const InputDecoration(
                              isDense: true,
                              labelText: '角色（可选，如：扫地）',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                    ],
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
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                    icon: const Icon(Icons.save),
                    label: const Text('保存排班'),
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
    String? roleOf(int studentId) {
      final text = roleCtrls[studentId]?.text.trim() ?? '';
      return text.isEmpty ? null : text;
    }

    final newMembers = [
      for (final s in students)
        if (selected.contains(s.id))
          DutyMember(
            studentId: s.id,
            name: s.name,
            role: roleOf(s.id),
          ),
    ];
    try {
      final oldMembers = List<DutyMember>.from(members);
      await ref.read(dutyRepositoryProvider).saveDay(
            cls.id,
            weekStart: weekStartOf(day),
            weekday: weekday,
            members: newMembers,
          );
      ref.read(undoManagerProvider.notifier).push(
        '${_names[weekday - 1]}（${formatDate(day).substring(5)}）排班',
        () async {
          await ref.read(dutyRepositoryProvider).saveDay(
                cls.id,
                weekStart: weekStartOf(day),
                weekday: weekday,
                members: oldMembers,
              );
          ref.invalidate(dutyWeekProvider);
          ref.invalidate(boardDataProvider);
        },
        kind: 'duty',
      );
      ref.invalidate(dutyWeekProvider);
      ref.invalidate(boardDataProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：$err')));
      }
    }
  }
}
