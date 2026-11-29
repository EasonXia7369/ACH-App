import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../../core/api/api_client.dart';
import '../class/class_providers.dart';
import 'messages_repository.dart';
import 'models.dart';

/// 消息页：班级聊天（文字/图片/语音/快捷短语/popup/删除，WS 实时）+ 家长留言。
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
  final _recorder = AudioRecorder();
  AudioPlayer? _player;
  bool _sending = false;
  bool _popup = false;
  bool _recording = false;
  DateTime? _recordStart;
  ParentMessage? _replyTo;
  int? _playingMsgId;

  @override
  void dispose() {
    _tab.dispose();
    _input.dispose();
    _focus.dispose();
    _recorder.dispose();
    _player?.dispose();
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
              const SnackBar(content: Text('回复请先点某条家长留言的「回复」')),
            );
          }
          return;
        }
        await repo.replyParent(cls.id, text, target.id);
        ref.invalidate(parentMessagesProvider);
      } else {
        await repo.sendText(cls.id, text, popup: _popup);
        ref.invalidate(chatMessagesProvider);
      }
      _input.clear();
      if (mounted) setState(() => _replyTo = null);
    } catch (err) {
      if (mounted) {
        if (err is DioException &&
            (err.type == DioExceptionType.connectionError ||
                err.type == DioExceptionType.connectionTimeout ||
                err.type == DioExceptionType.receiveTimeout)) {
          // 网络不通：入离线队列，恢复后自动重发。
          await ref.read(outboxProvider.notifier).enqueue(text);
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('当前离线，消息已排队待发')),
          );
        } else {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('发送失败：${serverError(err)}')));
        }
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAndSendImage() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 60,
      maxWidth: 1280,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.length > 400 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('图片超过 400KB，请换小图')));
      }
      return;
    }
    final mime = picked.mimeType ??
        (picked.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
    try {
      await ref.read(messagesRepositoryProvider).uploadMedia(
            cls.id,
            bytes: bytes,
            kind: 'image',
            mime: mime,
            popup: _popup,
          );
      ref.invalidate(chatMessagesProvider);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('发送失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _toggleRecord() async {
    if (_recording) {
      final path = await _recorder.stop();
      final start = _recordStart;
      setState(() => _recording = false);
      if (path == null || start == null) return;
      final duration = DateTime.now().difference(start);
      if (duration.inMilliseconds < 100 || duration.inMilliseconds > 65000) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('语音长度需在 0.1~65 秒')));
        }
        return;
      }
      final cls = ref.read(currentClassProvider);
      if (cls == null) return;
      final bytes = await _readFileBytes(path);
      if (bytes.isEmpty) return;
      try {
        await ref.read(messagesRepositoryProvider).uploadMedia(
              cls.id,
              bytes: bytes,
              kind: 'voice',
              mime: 'audio/mp4',
              durationMs: duration.inMilliseconds,
              popup: _popup,
            );
        ref.invalidate(chatMessagesProvider);
      } catch (err) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('发送失败：${serverError(err)}')),
          );
        }
      }
    } else {
      if (!await _recorder.hasPermission()) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('需要麦克风权限')));
        }
        return;
      }
      _recordStart = DateTime.now();
      setState(() => _recording = true);
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1),
        path: '${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
    }
  }

  Future<List<int>> _readFileBytes(String path) async {
    try {
      return File(path).readAsBytesSync();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _playVoice(ChatMessage m) async {
    if (_playingMsgId == m.id) {
      await _player?.stop();
      if (mounted) setState(() => _playingMsgId = null);
      return;
    }
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final bytes = await ref
        .read(messagesRepositoryProvider)
        .fetchMedia(cls.id, m.id);
    if (!mounted) return;
    _player?.dispose();
    final player = AudioPlayer();
    _player = player;
    await player.play(BytesSource(Uint8List.fromList(bytes)));
    if (mounted) setState(() => _playingMsgId = m.id);
    player.onPlayerComplete.first.then((_) {
      if (mounted) setState(() => _playingMsgId = null);
    });
  }

  Future<void> _deleteMessage(ChatMessage m) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref.read(messagesRepositoryProvider).deleteMessage(cls.id, m.id);
      ref.invalidate(chatMessagesProvider);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('删除失败：${serverError(err)}')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 打开消息页即标记已读（角标消除）。
    ref.listen(chatMessagesProvider, (prev, next) {
      final latest = next.value?.lastOrNull?.id ?? 0;
      if (latest > 0) {
        ref.read(chatSeenProvider.notifier).markSeen(latest);
      }
    });
    final outbox = ref.watch(outboxProvider);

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
          if (outbox.isNotEmpty)
            Material(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.outbox),
                title: Text('有 ${outbox.length} 条离线待发消息'),
                trailing: TextButton(
                  onPressed: () => ref.read(outboxProvider.notifier).flush(),
                  child: const Text('立即重发'),
                ),
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tab,
              children: [
                _ChatTab(
                  onPlayVoice: _playVoice,
                  onDelete: _deleteMessage,
                  playingMsgId: _playingMsgId,
                ),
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
                  if (_recording)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '正在录音…（再点一次结束并发送）',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  _QuickPhrasesRow(
                    onPick: (p) {
                      _input.text = _input.text.isEmpty ? p : '${_input.text}$p';
                      _focus.requestFocus();
                    },
                  ),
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
                      IconButton(
                        onPressed: _tab.index == 0 ? _pickAndSendImage : null,
                        icon: const Icon(Icons.image_outlined),
                        tooltip: '发图片',
                      ),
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
                      IconButton(
                        onPressed: _tab.index == 0 ? _toggleRecord : null,
                        icon: Icon(
                          _recording ? Icons.stop_circle : Icons.mic_none,
                          color: _recording
                              ? Theme.of(context).colorScheme.error
                              : null,
                        ),
                        tooltip: _recording ? '结束录音' : '录语音',
                      ),
                      IconButton(
                        onPressed: _tab.index == 0
                            ? () => setState(() => _popup = !_popup)
                            : null,
                        icon: Icon(
                          _popup ? Icons.fullscreen : Icons.fullscreen_outlined,
                          color: _popup
                              ? Theme.of(context).colorScheme.primary
                              : null,
                        ),
                        tooltip: '大屏弹卡',
                      ),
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

class _QuickPhrasesRow extends ConsumerWidget {
  const _QuickPhrasesRow({required this.onPick});

  final void Function(String) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phrases = ref.watch(quickPhrasesProvider).value ?? const <String>[];
    if (phrases.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final p in phrases.take(12))
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                label: Text(p, style: const TextStyle(fontSize: 12)),
                onPressed: () => onPick(p),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChatTab extends ConsumerWidget {
  const _ChatTab({
    required this.onPlayVoice,
    required this.onDelete,
    required this.playingMsgId,
  });

  final void Function(ChatMessage) onPlayVoice;
  final void Function(ChatMessage) onDelete;
  final int? playingMsgId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(chatMessagesProvider);

    return messages.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('加载失败：$e')),
      data: (list) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(chatMessagesProvider),
        child: list.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('还没有消息')),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, i) {
                  final m = list[i];
                  return _Bubble(
                    message: m,
                    playing: playingMsgId == m.id,
                    onPlayVoice: () => onPlayVoice(m),
                    onLongPress: () => onDelete(m),
                  );
                },
              ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.playing,
    required this.onPlayVoice,
    required this.onLongPress,
  });

  final ChatMessage message;
  final bool playing;
  final VoidCallback onPlayVoice;
  final VoidCallback onLongPress;

  Future<void> _showImageFullscreen(
    BuildContext context,
    List<int> bytes,
  ) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                maxScale: 4,
                child: Image.memory(
                  Uint8List.fromList(bytes),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Text(
                    '[图片加载失败]',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = message;
    final mine = m.isTeacher;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.72,
          ),
          child: M3ECard(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.senderName,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                  ),
                  if (m.kind == 'text' && m.body.isNotEmpty) Text(m.body),
                  if (m.kind == 'image')
                    Consumer(
                      builder: (context, ref, _) {
                        final media = ref.watch(mediaBytesProvider(m.id));
                        return media.when(
                          loading: () => const SizedBox(
                            width: 120,
                            height: 90,
                            child: Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          ),
                          error: (e, _) => Text('[图片加载失败]',
                              style: Theme.of(context).textTheme.bodySmall),
                          data: (bytes) => GestureDetector(
                            onTap: () => _showImageFullscreen(
                              context,
                              bytes,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.memory(
                                Uint8List.fromList(bytes),
                                width: 160,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const Text('[图片]'),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  if (m.kind == 'voice')
                    InkWell(
                      onTap: onPlayVoice,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            playing ? Icons.pause_circle : Icons.play_circle,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '播放语音'
                            '${m.mediaDurationMs > 0 ? ' ${m.mediaDurationMs ~/ 1000}″' : ''}',
                          ),
                        ],
                      ),
                    ),
                  if (m.popup)
                    Text(
                      '[大屏弹出]',
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(
                            color: Theme.of(context).colorScheme.tertiary,
                          ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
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
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, i) {
                  final m = list[i];
                  return _ParentThread(
                    message: m,
                    onReply: onReply,
                    onDelete: () => _deleteParentMessage(context, ref, m),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _deleteParentMessage(
    BuildContext context,
    WidgetRef ref,
    ParentMessage m,
  ) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除该家长留言？'),
        content: const Text('删除后无法恢复。'),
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
    try {
      await ref
          .read(messagesRepositoryProvider)
          .deleteParentMessage(cls.id, m.id);
      ref.invalidate(parentMessagesProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('删除失败：${serverError(err)}')));
      }
    }
  }
}

/// 一条家长留言 + 老师回复的对话串：家长靠左（灰）、老师靠右（主题色）。
class _ParentThread extends StatelessWidget {
  const _ParentThread({
    required this.message,
    required this.onReply,
    required this.onDelete,
  });

  final ParentMessage message;
  final void Function(ParentMessage) onReply;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final m = message;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 家长消息：靠左
        GestureDetector(
          onDoubleTap: () => onReply(m),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.76,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                        bottomLeft: Radius.circular(4),
                        bottomRight: Radius.circular(16),
                      ),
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
                                color: colorScheme.tertiary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        Text(m.body),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.reply,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  tooltip: '回复',
                  onPressed: () => onReply(m),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: colorScheme.error,
                  ),
                  tooltip: '删除',
                  onPressed: onDelete,
                ),
              ),
            ],
          ),
        ),
        // 老师回复：靠右
        if (m.replyBody != null)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.76,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.replyName ?? '老师',
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      Text(m.replyBody!),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
