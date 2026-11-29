import '../../core/api/json.dart';
// 服务端基础模型。业务模块的模型随里程碑补充。

class ApiUser {
  const ApiUser({
    required this.id,
    required this.name,
    required this.role,
    this.schoolId,
  });

  final int id;
  final String name;

  /// `teacher` / `admin` / `student`
  final String role;
  final int? schoolId;

  bool get isStudent => role == 'student';
  bool get isAdmin => role == 'admin';

  factory ApiUser.fromJson(Map<String, dynamic> json) => ApiUser(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String,
        role: json['role'] as String,
        schoolId: json['schoolId'] == null
            ? null
            : (json['schoolId'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role,
        'schoolId': schoolId,
      };
}

class ConsentInfo {
  const ConsentInfo({
    required this.version,
    required this.agreed,
    this.consentedAt,
  });

  final String version;
  final bool agreed;
  final String? consentedAt;

  factory ConsentInfo.fromJson(Map<String, dynamic> json) => ConsentInfo(
        version: json['version'] as String,
        agreed: jsonBool(json['agreed']) ?? false,
        consentedAt: json['consented_at'] as String?,
      );
}

class LoginResult {
  const LoginResult({
    required this.token,
    required this.user,
    this.consent,
  });

  final String token;
  final ApiUser user;
  final ConsentInfo? consent;

  factory LoginResult.fromJson(Map<String, dynamic> json) => LoginResult(
        token: json['token'] as String,
        user: ApiUser.fromJson(json['user'] as Map<String, dynamic>),
        consent: json['consent'] == null
            ? null
            : ConsentInfo.fromJson(json['consent'] as Map<String, dynamic>),
      );
}

class MeResult {
  const MeResult({required this.user, this.consent});

  final ApiUser user;
  final ConsentInfo? consent;

  factory MeResult.fromJson(Map<String, dynamic> json) => MeResult(
        user: ApiUser.fromJson(json['user'] as Map<String, dynamic>),
        consent: json['consent'] == null
            ? null
            : ConsentInfo.fromJson(json['consent'] as Map<String, dynamic>),
      );
}
