import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../class/class_providers.dart';
import '../class/models.dart';
import 'board_providers.dart';
import 'quote_providers.dart';

/// 首页看板：今日值日生 / 课程 / 作业 / 考勤异常。
class BoardPage extends ConsumerWidget {
  const BoardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cls = ref.watch(currentClassProvider);
    final board = ref.watch(boardDataProvider);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_calendar),
            tooltip: '考勤登记',
            onPressed: () => context.push('/attendance'),
          ),
          IconButton(
            icon: const Icon(Icons.event_busy),
            tooltip: '请假审批',
            onPressed: () => context.push('/leaves'),
          ),
        ],
        title: GestureDetector(
          onTap: () => _pickClass(context, ref),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(cls?.name ?? '首页'),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
        centerTitle: false,
      ),
      body: board.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) {
          final msg = e is StateError && e.message == 'NO_CLASS'
              ? '暂无可访问的班级'
              : '加载失败：$e';
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(msg, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                M3EButton(
                  onPressed: () => ref.invalidate(boardDataProvider),
                  label: const Text('重试'),
                ),
              ],
            ),
          );
        },
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(boardDataProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(
                '${data.day} · ${_weekday(data.day)}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 12),
              _QuoteCard(),
              const SizedBox(height: 14),
              _SectionCard(
                icon: Icons.groups,
                title: '今日值日生',
                isEmpty: data.duty.members.isEmpty,
                emptyText: '今日未排值日',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in data.duty.members)
                      M3EChip(
                        label: m.role == null || m.role!.isEmpty
                            ? m.name
                            : '${m.name}·${m.role}',
                      ),
                  ],
                ),
              ),
              _SectionCard(
                icon: Icons.schedule,
                title: '今日课程',
                isEmpty: data.timetable.periods.isEmpty,
                emptyText: '今日未排课',
                child: Column(
                  children: [
                    for (final p in data.timetable.periods)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 28,
                              child: Text(
                                '${p.period}',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ),
                            Text(p.subject),
                            if (p.teacher != null && p.teacher!.isNotEmpty)
                              Text(
                                '  ${p.teacher}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              _SectionCard(
                icon: Icons.edit_note,
                title: '今日作业',
                isEmpty: data.tasks.isEmpty ||
                    data.tasks.every((t) => (t.content ?? '').isEmpty),
                emptyText: '今日无作业',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final t in data.tasks)
                      if ((t.content ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.subject,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(t.content!)),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
              _SectionCard(
                icon: Icons.flag,
                title: '今日考勤异常',
                isEmpty: data.attendance.isEmpty,
                emptyText: '全员正常 ✅',
                child: Column(
                  children: [
                    for (final r in data.attendance)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Text(r.name ?? '#${r.studentId}'),
                            const SizedBox(width: 8),
                            M3EChip(
                              label: '${kSlotLabels[r.slot] ?? r.slot}'
                                  '${kStatusLabels[r.status] ?? r.status}',
                            ),
                            if (r.note != null && r.note!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  r.note!,
                                  style: Theme.of(context).textTheme.bodySmall,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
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
    );
  }

  String _weekday(String day) {
    const names = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final d = DateTime.parse(day);
    return names[d.weekday - 1];
  }

  Future<void> _pickClass(BuildContext context, WidgetRef ref) async {
    final classes = ref.read(classesProvider).value ?? const <ClassInfo>[];
    final current = ref.read(currentClassProvider);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Text(
                '选择班级',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            for (final c in classes)
              ListTile(
                leading: Icon(
                  c.id == current?.id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: c.id == current?.id
                      ? Theme.of(sheetContext).colorScheme.primary
                      : null,
                ),
                title: Text(c.name),
                subtitle: c.grade == null ? null : Text(c.grade!),
                onTap: () {
                  ref.read(currentClassIdProvider.notifier).select(c.id);
                  ref.invalidate(boardDataProvider);
                  Navigator.of(sheetContext).pop();
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// 每日寄语卡（builtin 池或一言，按日期稳定）。
class _QuoteCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = ref.watch(dailyQuoteProvider).value;
    if (quote == null || quote.isEmpty) return const SizedBox.shrink();
    return M3ECard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              Icons.format_quote,
              size: 18,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                quote,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
    required this.isEmpty,
    required this.emptyText,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final bool isEmpty;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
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
                    icon,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(title, style: textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 10),
              isEmpty
                  ? Text(
                      emptyText,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    )
                  : child,
            ],
          ),
        ),
      ),
    );
  }
}
