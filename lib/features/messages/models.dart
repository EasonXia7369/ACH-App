import '../../core/api/json.dart';
// 消息域模型：班级聊天 + 家长留言。本轮只做文字；图片/语音媒体后续接入。

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderRole,
    required this.senderName,
    required this.kind,
    required this.body,
    this.popup = false,
    this.hasMedia = false,
    this.mediaDurationMs = 0,
    required this.createdAt,
  });

  final int id;
  final String senderRole; // teacher / student
  final String senderName;
  final String kind; // text / image / voice
  final String body;
  final bool popup;
  final bool hasMedia;
  final int mediaDurationMs;
  final String createdAt;

  bool get isTeacher => senderRole == 'teacher';
  bool get isText => kind == 'text';

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: (json['id'] as num).toInt(),
        senderRole: json['sender_role'] as String,
        senderName: json['sender_name'] as String,
        kind: json['kind'] as String,
        body: json['body'] as String? ?? '',
        popup: jsonBool(json['popup']) ?? false,
        hasMedia: jsonBool(json['has_media']) ?? false,
        createdAt: json['created_at'] as String? ?? '',
      );
}

class ParentMessage {
  const ParentMessage({
    required this.id,
    required this.senderType,
    required this.senderName,
    required this.body,
    required this.createdAt,
    this.replyTo,
    this.replyName,
    this.replyBody,
  });

  final int id;
  final String senderType; // parent / teacher
  final String senderName;
  final String body;
  final String createdAt;
  final int? replyTo;
  final String? replyName;
  final String? replyBody;

  bool get isParent => senderType == 'parent';

  factory ParentMessage.fromJson(Map<String, dynamic> json) => ParentMessage(
        id: (json['id'] as num).toInt(),
        senderType: json['sender_type'] as String,
        senderName: json['sender_name'] as String,
        body: json['body'] as String? ?? '',
        createdAt: json['created_at'] as String? ?? '',
        replyTo: json['reply_to'] == null
            ? null
            : (json['reply_to'] as num).toInt(),
        replyName: json['reply_name'] as String?,
        replyBody: json['reply_body'] as String?,
      );
}
