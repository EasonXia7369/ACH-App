import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../messages/messages_repository.dart';
import 'undo_bar.dart';

/// 底部导航壳：首页 / 作业 / 成绩 / 消息 / 我的。
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 大屏弹卡消息：全屏展示直至用户点击关闭。
    ref.listen(popupMessageProvider, (prev, next) {
      if (next != null) {
        showDialog<void>(
          context: context,
          barrierDismissible: true,
          builder: (dialogContext) => AlertDialog(
            title: Row(
              children: [
                Icon(
                  Icons.campaign,
                  color: Theme.of(dialogContext).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(next.senderName)),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(next.body, style: Theme.of(dialogContext).textTheme.bodyLarge),
                ],
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  ref.read(popupMessageProvider.notifier).consume();
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('知道了'),
              ),
            ],
          ),
        ).then((_) => ref.read(popupMessageProvider.notifier).consume());
      }
    });

    final unread = ref.watch(chatMessagesProvider).value;
    final seen = ref.watch(chatSeenProvider);
    final hasUnread =
        unread != null && unread.isNotEmpty && unread.last.id > seen;
    return Scaffold(
      body: shell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const UndoBar(),
          M3ENavigationBar(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: (i) =>
                shell.goBranch(i, initialLocation: i == shell.currentIndex),
            destinations: [
              M3ENavigationBarDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: '首页',
              ),
              M3ENavigationBarDestination(
                icon: Icon(Icons.edit_note_outlined),
                selectedIcon: Icon(Icons.edit_note),
                label: '作业',
              ),
              M3ENavigationBarDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights),
                label: '成绩',
              ),
              M3ENavigationBarDestination(
                icon: Icon(Icons.chat_bubble_outline),
                selectedIcon: Icon(Icons.chat_bubble),
                label: '消息',
                badgeDot: hasUnread,
              ),
              M3ENavigationBarDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: '我的',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
