import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../class/class_providers.dart';
import 'messages_repository.dart';
import 'models.dart';

/// 消息页：班级聊天 / 家长留言 双 tab（文字版；图片语音与实时通道后续接入）。
class MessagesPage extends ConsumerStatefulWidget {
  const MessagesPage({super.key});

  @override
  ConsumerState<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends ConsumerState<MessagesPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this)
    ..addListener(() => mounted ? setState(() {}) : null);
  final _input = TextEditingController();
  final _focus = FocusNode();
  bool _sending = false;
  ParentMessage? _replyTo;

  @override
  void dispose() {
    _tab.dispose();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    setState(() => _sending = true);
    try {
      final repo = ref.read(messagesRepositoryProvider);
      if (_tab.index == 1) {
        final target = _replyTo;
        if (target == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('回复请先点某条家长留言右上角的「回复」')),
            );
          }
          return;
        }
        await repo.replyParent(cls.id, text, target.id);
        ref.invalidate(parentMessagesProvider);
      } else {
        await repo.sendText(cls.id, text);
        ref.invalidate(chatMessagesProvider);
      }
      _input.clear();
      if (mounted) setState(() => _replyTo = null);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('发送失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('消息'),
        bottom: TabBar(controller: _tab, tabs: const [
          Tab(text: '班级聊天'),
          Tab(text: '家长留言'),
        ]),
      ),
      body: Column(
        children: [
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                _ChatTab(),
                _ParentTab(onReply: (m) {
                  setState(() => _replyTo = m);
                  _focus.requestFocus();
                }),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Column(
                children: [
                  if (_replyTo != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        label: Text(
                          '回复 ${_replyTo!.senderName}：${_replyTo!.body}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onDeleted: () => setState(() => _replyTo = null),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          focusNode: _focus,
                          maxLines: 1,
                          decoration: InputDecoration(
                            hintText: _tab.index == 1
                                ? _replyTo == null
                                    ? '先选择要回复的家长留言'
                                    : '回复内容'
                                : '发消息给全班',
                            border: const OutlineInputBorder(),
                          ),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : _send,
                        icon: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.send),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(chatMessagesProvider);

    return messages.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('加载失败：$e')),
      data: (list) {
        final shown = list.where((m) => m.isText || m.hasMedia).toList();
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(chatMessagesProvider),
          child: shown.isEmpty
              ? ListView(
                  children: const [
                    SizedBox(height: 120),
                    Center(child: Text('还没有消息')),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, i) {
                    final m = shown[i];
                    return Align(
                      alignment: m.isTeacher
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.72,
                        ),
                        child: M3ECard(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.senderName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                ),
                                Text(m.body),
                                if (!m.isText)
                                  Text(
                                    '[${m.kind == 'image' ? '图片' : '语音'}]',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .outline,
                                        ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

class _ParentTab extends ConsumerWidget {
  const _ParentTab({required this.onReply});

  final void Function(ParentMessage) onReply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(parentMessagesProvider);

    return messages.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('加载失败：$e')),
      data: (list) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(parentMessagesProvider),
        child: list.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('暂无家长留言')),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final m = list[i];
                  return M3ECard(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                m.senderName,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => onReply(m),
                                child: const Text('回复'),
                              ),
                            ],
                          ),
                          Text(m.body),
                          if (m.replyBody != null) ...[
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '↩ ${m.replyName ?? '老师'}：${m.replyBody}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
