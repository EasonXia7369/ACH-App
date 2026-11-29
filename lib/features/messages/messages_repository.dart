import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../class/class_providers.dart';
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

  Future<void> sendText(int classId, String body) async {
    await _dio.post(
      '/api/classes/$classId/messages',
      data: {'body': body},
    );
  }

  Future<List<ParentMessage>> parentMessages(int classId, {int after = 0}) async {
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

  Future<void> deleteChatMessage(int classId, int msgId) =>
      _dio.delete('/api/classes/$classId/messages/$msgId');
}

final messagesRepositoryProvider = Provider<MessagesRepository>(
  (ref) => MessagesRepository(ref.watch(dioProvider)),
);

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
