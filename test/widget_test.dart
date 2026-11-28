import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ark_class_hub/core/api/models.dart';
import 'package:ark_class_hub/core/storage/token_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TokenStore 设备标识首次生成并持久复用', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TokenStore();

    final id = await store.deviceId();
    expect(id, hasLength(32));
    expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(id), isTrue);

    // 第二次读取返回同一标识（持久化）。
    expect(await store.deviceId(), id);
  });

  test('TokenStore 会话保存与清除', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TokenStore();

    expect(await store.token(), isNull);

    const user = ApiUser(id: 1, name: '测试老师', role: 'teacher');
    await store.saveSession('abc', user);
    expect(await store.token(), 'abc');
    final restored = await store.user();
    expect(restored?.name, '测试老师');
    expect(restored?.role, 'teacher');

    await store.clear();
    expect(await store.token(), isNull);
    expect(await store.user(), isNull);
  });
}
