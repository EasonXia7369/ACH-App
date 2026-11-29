import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/constants.dart';
import '../attendance/attendance_repository.dart';
import '../class/class_providers.dart';
import '../duty/duty_providers.dart';
import '../homework/homework_providers.dart';
import '../leaves/leaves_repository.dart';
import 'models.dart';

class MessagesRepository {
  MessagesRepository(this._dio);

  final Dio _dio;

  Future<List<ChatMessage>> chat(int classId, {int after = 0}) async {
    final r = await _dio.get(
      '/api/classes/$classId/messages',
      queryParameters: {'after': after, 'limit': 100},
    );
    return (asMap(r.data)['messages'] as List<dynamic>? ?? const [])
        .map((e) => ChatMessage.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> sendText(int classId, String body, {bool popup = false}) async {
    await _dio.post(
      '/api/classes/$classId/messages',
      data: {'body': body, 'popup': popup},
    );
  }

  /// 媒体上传：原始二进制 body + query 参数（≤400KB；语音 0.1~65s）。
  Future<void> uploadMedia(
    int classId, {
    required List<int> bytes,
    required String kind, // image | voice
    required String mime,
    int durationMs = 0,
    bool popup = false,
  }) async {
    await _dio.post(
      '/api/classes/$classId/messages/upload',
      queryParameters: {
        'kind': kind,
        'mime': mime,
        'duration': durationMs,
        'popup': popup,
      },
      data: Stream.fromIterable([bytes]),
      options: Options(headers: {'Content-Type': 'application/octet-stream'}),
    );
  }

  Future<List<int>> fetchMedia(int classId, int msgId) async {
    final r = await _dio.get<List<int>>(
      '/api/classes/$classId/messages/media/$msgId',
      options: Options(responseType: ResponseType.bytes),
    );
    return r.data ?? const [];
  }

  Future<void> deleteMessage(int classId, int msgId) =>
      _dio.delete('/api/classes/$classId/messages/$msgId');

  Future<List<ParentMessage>> parentMessages(
    int classId, {
    int after = 0,
  }) async {
    final r = await _dio.get(
      '/api/classes/$classId/parent-messages',
      queryParameters: {'after': after},
    );
    return (asMap(r.data)['messages'] as List<dynamic>? ?? const [])
        .map(
          (e) => ParentMessage.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  /// 老师回复必须引用某条家长留言。
  Future<void> replyParent(int classId, String body, int replyTo) async {
    await _dio.post(
      '/api/classes/$classId/parent-messages',
      data: {'body': body, 'reply_to': replyTo},
    );
  }

  Future<void> deleteParentMessage(int classId, int msgId) =>
      _dio.delete('/api/classes/$classId/parent-messages/$msgId');

  Future<List<String>> quickPhrases(int classId) async {
    final r = await _dio.get('/api/classes/$classId/quick-phrases');
    return (asMap(r.data)['phrases'] as List<dynamic>? ?? const [])
        .cast<String>();
  }

  Future<void> saveQuickPhrases(int classId, List<String> phrases) async {
    await _dio.put(
      '/api/classes/$classId/quick-phrases',
      data: {'phrases': phrases},
    );
  }
}

final messagesRepositoryProvider = Provider<MessagesRepository>(
  (ref) => MessagesRepository(ref.watch(dioProvider)),
);

/// WS 实时通道单例；app.dart 随当前班级接线（有班连，无班断）。
final realtimeServiceProvider = Provider<RealtimeService>((ref) {
  final service = RealtimeService(ref);
  ref.onDispose(service.dispose);
  return service;
});

final chatMessagesProvider =
    FutureProvider.autoDispose<List<ChatMessage>>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(messagesRepositoryProvider).chat(cls.id);
});

final parentMessagesProvider =
    FutureProvider.autoDispose<List<ParentMessage>>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(messagesRepositoryProvider).parentMessages(cls.id);
});

final quickPhrasesProvider =
    FutureProvider.autoDispose<List<String>>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) return const [];
  return ref.watch(messagesRepositoryProvider).quickPhrases(cls.id);
});

/// WS 实时通道：登录后随班级连接，收到事件即递增 tick 触发重拉。
/// tick 值本身无意义，仅作为 watch 依赖实现「事件驱动刷新」。
class RealtimeService {
  RealtimeService(this._ref);

  final Ref _ref;
  WebSocketChannel? _channel;
  Timer? _ping;
  int _retries = 0;
  int? _classId;
  bool _disposed = false;

  void connect(int classId) {
    if (_classId == classId) return;
    disconnect();
    _classId = classId;
    _open();
  }

  void disconnect() {
    _ping?.cancel();
    _ping = null;
    _channel?.sink.close();
    _channel = null;
    _classId = null;
    _retries = 0;
  }

  Future<void> _open() async {
    final classId = _classId;
    if (classId == null || _disposed) return;
    final token = await _ref.watch(tokenStoreProvider).token();
    if (token == null || token.isEmpty) return;
    try {
      final channel = WebSocketChannel.connect(
        Uri.parse('$kWsBase/api/classes/$classId/messages/ws?token=$token'),
      );
      await channel.ready;
      _channel = channel;
      _retries = 0;
      _ping = Timer.periodic(const Duration(seconds: 30), (_) {
        channel.sink.add('ping');
      });
      channel.stream.listen(
        (data) => _handle(data),
        onDone: () => _scheduleReconnect(),
        onError: (_) => _scheduleReconnect(),
      );
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed || _classId == null) return;
    final delay = Duration(seconds: (2 << (++_retries > 4 ? 4 : _retries)).clamp(2, 30));
    Timer(delay, () {
      if (_classId != null && !_disposed) _open();
    });
  }

  void _handle(dynamic data) {
    if (data is! String || !data.startsWith('{')) return;
    try {
      final event = jsonDecode(data) as Map<String, dynamic>;
      final type = event['type'];
      switch (type) {
        case 'message':
          _ref.invalidate(chatMessagesProvider);
          // 大屏弹卡消息：解析并投递给壳层全屏展示。
          try {
            final msg = ChatMessage.fromJson(
              Map<String, dynamic>.from(event['message'] as Map),
            );
            if (msg.popup) {
              _ref.read(popupMessageProvider.notifier).emit(msg);
            }
          } catch (_) {}
        case 'message-deleted':
          _ref.invalidate(chatMessagesProvider);
        case 'parent-message':
        case 'parent-message-deleted':
          _ref.invalidate(parentMessagesProvider);
        case 'refresh':
          // 广播分区失效：整组 family 一起失效（看板/作业/考勤/值日/请假）。
          switch (event['scope']) {
            case 'tasks':
              _ref.invalidate(homeworkDayProvider);
            case 'attendance':
              _ref.invalidate(attendanceDayProvider);
            case 'duty':
              _ref.invalidate(dutyWeekProvider);
            case 'leaves':
              _ref.invalidate(leavesProvider);
          }
      }
    } catch (_) {}
  }

  void dispose() {
    _disposed = true;
    disconnect();
  }
}

/// 全屏弹卡消息事件（壳层监听展示，关闭后 consume）。
class PopupMessageNotifier extends Notifier<ChatMessage?> {
  @override
  ChatMessage? build() => null;

  void emit(ChatMessage m) => state = m;

  void consume() => state = null;
}

final popupMessageProvider =
    NotifierProvider<PopupMessageNotifier, ChatMessage?>(PopupMessageNotifier.new);

/// 班级聊天已读水位（ark-seen-{classId}，切班自动重载）。
class ChatSeen extends Notifier<int> {
  @override
  int build() {
    final classId = ref.watch(currentClassIdProvider);
    _restore(classId);
    return 0;
  }

  static const _kPrefix = 'ark-seen-';

  Future<void> _restore(int? classId) async {
    if (classId == null) return;
    final p = await SharedPreferences.getInstance();
    final saved = p.getInt('$_kPrefix\$classId');
    if (saved != null && saved > state) state = saved;
  }

  void markSeen(int latest) {
    if (latest <= state) return;
    state = latest;
    final classId = ref.read(currentClassIdProvider);
    if (classId != null) {
      SharedPreferences.getInstance().then((p) => p.setInt('$_kPrefix\$classId', latest));
    }
  }
}

final chatSeenProvider = NotifierProvider<ChatSeen, int>(ChatSeen.new);

/// 离线待发队列（仅文字；网络失败自动入队，恢复后 flush 重发）。
class Outbox extends Notifier<List<String>> {
  @override
  List<String> build() {
    _restore();
    return [];
  }

  static const _kQueue = 'ark-msg-queue';

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kQueue);
    if (raw != null) {
      try {
        state = (jsonDecode(raw) as List<dynamic>).cast<String>();
      } catch (_) {}
    }
  }

  Future<void> _persist() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kQueue, jsonEncode(state));
  }

  Future<void> enqueue(String body) async {
    state = [...state, body];
    await _persist();
  }

  Future<void> flush() async {
    if (state.isEmpty) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final remaining = <String>[];
    for (final body in state) {
      try {
        await ref.read(messagesRepositoryProvider).sendText(cls.id, body);
      } catch (_) {
        remaining.add(body);
      }
    }
    state = remaining;
    await _persist();
  }
}

final outboxProvider = NotifierProvider<Outbox, List<String>>(Outbox.new);

/// 媒体字节缓存（内存）：msgId → PNG/WebM bytes。
final mediaBytesProvider =
    FutureProvider.autoDispose.family<List<int>, int>((ref, msgId) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(messagesRepositoryProvider).fetchMedia(cls.id, msgId);
});
