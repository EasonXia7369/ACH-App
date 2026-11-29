/// 把动态响应体转成可解包的 Map。
Map<String, dynamic> asMap(dynamic data) =>
    Map<String, dynamic>.from(data as Map);
