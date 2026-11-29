import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/undo.dart';

/// 底部撤销提示条：新操作后弹出 9 秒，点击撤销栈顶。
/// 挂在 AppShell 的 Scaffold 上方。
class UndoBar extends ConsumerStatefulWidget {
  const UndoBar({super.key});

  @override
  ConsumerState<UndoBar> createState() => _UndoBarState();
}

class _UndoBarState extends ConsumerState<UndoBar> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    ref.listen(undoManagerProvider, (prev, next) {
      if (next.length > (prev?.length ?? 0)) {
        // 有新操作：弹条并 9 秒后自动收起。
        setState(() => _visible = true);
        Future.delayed(const Duration(seconds: 9), () {
          if (mounted) setState(() => _visible = false);
        });
      } else if (next.isEmpty) {
        setState(() => _visible = false);
      }
    });

    if (!_visible) return const SizedBox.shrink();
    final entries = ref.watch(undoManagerProvider);
    if (entries.isEmpty) return const SizedBox.shrink();
    final top = entries.last;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
        child: M3ECard(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                Icon(
                  Icons.history,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${top.kindLabel} · ${top.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    setState(() => _visible = false);
                    await ref.read(undoManagerProvider.notifier).undoTop();
                  },
                  child: const Text('撤销'),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () => setState(() => _visible = false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 撤销历史面板：最近 30 步，可选一条往前回退。
class UndoHistoryPage extends ConsumerWidget {
  const UndoHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(undoManagerProvider);
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('撤销历史'),
        actions: [
          TextButton(
            onPressed:
                entries.isEmpty ? null : () => ref.read(undoManagerProvider.notifier).clear(),
            child: const Text('清空'),
          ),
        ],
      ),
      body: entries.isEmpty
          ? const Center(child: Text('暂无可撤销的操作（30 分钟内有效）'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final e = entries[i];
                final minutesAgo = now.difference(e.at).inMinutes;
                return ListTile(
                  leading: Icon(
                    switch (e.kind) {
                      'attendance' => Icons.edit_calendar_outlined,
                      'homework' => Icons.edit_note_outlined,
                      'exam' => Icons.insights_outlined,
                      'duty' => Icons.event_note_outlined,
                      'leave' => Icons.event_busy_outlined,
                      _ => Icons.history,
                    },
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(e.label),
                  subtitle: Text(
                    '${e.kindLabel} · ${minutesAgo <= 0 ? '刚刚' : '$minutesAgo 分钟前'}',
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      await ref.read(undoManagerProvider.notifier).undoToEntry(e);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text('回退到此处'),
                  ),
                );
              },
            ),
    );
  }
}

/// 打开撤销历史。
void showUndoHistory(BuildContext context) => context.push('/undo-history');
