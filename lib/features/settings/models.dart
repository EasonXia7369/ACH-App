// 班级设置域模型：改名/科目/学生密码/快捷短语/寄语/家长视图/审计。

class QuoteConfig {
  const QuoteConfig({
    required this.source,
    this.cats = const [],
    this.maxLength = 60,
    this.refreshMinutes = 0,
  });

  /// builtin | hitokoto
  final String source;
  final List<String> cats;
  final int maxLength;
  final int refreshMinutes;

  factory QuoteConfig.fromJson(Map<String, dynamic> json) => QuoteConfig(
        source: json['source'] as String? ?? 'builtin',
        cats: (json['cats'] as List<dynamic>? ?? const []).cast<String>(),
        maxLength: (json['max_length'] as num?)?.toInt() ?? 60,
        refreshMinutes: (json['refresh_minutes'] as num?)?.toInt() ?? 0,
      );

  QuoteConfig copyWith({
    String? source,
    List<String>? cats,
    int? maxLength,
    int? refreshMinutes,
  }) =>
      QuoteConfig(
        source: source ?? this.source,
        cats: cats ?? this.cats,
        maxLength: maxLength ?? this.maxLength,
        refreshMinutes: refreshMinutes ?? this.refreshMinutes,
      );

  Map<String, dynamic> toJson() => {
        'source': source,
        'cats': cats,
        'max_length': maxLength,
        'refresh_minutes': refreshMinutes,
      };
}

class ParentLink {
  const ParentLink({required this.key, required this.code});

  final String key;
  final String code;

  factory ParentLink.fromJson(Map<String, dynamic> json) => ParentLink(
        key: json['key'] as String,
        code: json['code'] as String,
      );
}

class AuditLog {
  const AuditLog({
    required this.ts,
    required this.actor,
    required this.action,
    this.detail,
  });

  final String ts;
  final String actor;
  final String action;
  final String? detail;

  factory AuditLog.fromJson(Map<String, dynamic> json) => AuditLog(
        ts: json['ts'] as String,
        actor: json['actor'] as String? ?? '',
        action: json['action'] as String? ?? '',
        detail: json['detail'] as String?,
      );
}
