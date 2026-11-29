/// 把动态响应体转成可解包的 Map。
Map<String, dynamic> asMap(dynamic data) =>
    Map<String, dynamic>.from(data as Map);

/// 宽容布尔解析：服务端（D1/SQLite）会把布尔存成 0/1 整数返回，
/// 直接 `as bool?` 会抛 "int is not a subtype of bool"。
bool? jsonBool(dynamic v) {
  if (v == null) return null;
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return null;
}
