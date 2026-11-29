import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import 'ai_settings_repository.dart';

/// AI 设置页（管理员）：自配 API Key / BaseUrl / Model + 连通测试。
class AiSettingsPage extends ConsumerStatefulWidget {
  const AiSettingsPage({super.key});

  @override
  ConsumerState<AiSettingsPage> createState() => _AiSettingsPageState();
}

class _AiSettingsPageState extends ConsumerState<AiSettingsPage> {
  final _keyCtrl = TextEditingController();
  final _baseUrlCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  bool _busy = false;
  AiConfig? _config;
  String? _note;
  (bool, String)? _testResult;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    _baseUrlCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final config = await ref.read(aiSettingsRepositoryProvider).get();
      if (!mounted) return;
      setState(() {
        _config = config;
        _baseUrlCtrl.text = config.baseUrl;
        _modelCtrl.text = config.model;
        _note = config.hasKey ? '已配置 Key：${config.keyMask}' : '未配置自配 Key';
      });
    } catch (err) {
      if (mounted) {
        setState(() => _note = '加载失败：${serverError(err)}');
      }
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _testResult = null;
    });
    try {
      await ref.read(aiSettingsRepositoryProvider).save(
            apiKey: _keyCtrl.text.trim().isEmpty ? null : _keyCtrl.text.trim(),
            baseUrl: _baseUrlCtrl.text.trim(),
            model: _modelCtrl.text.trim(),
          );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('AI 配置已保存')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _testResult = null;
    });
    try {
      final (ok, sample) = await ref.read(aiSettingsRepositoryProvider).test(
            apiKey: _keyCtrl.text.trim().isEmpty ? null : _keyCtrl.text.trim(),
            baseUrl: _baseUrlCtrl.text.trim(),
            model: _modelCtrl.text.trim().isEmpty ? null : _modelCtrl.text.trim(),
          );
      if (mounted) setState(() => _testResult = (ok, sample));
    } catch (err) {
      if (mounted) setState(() => _testResult = (false, serverError(err)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;

    return Scaffold(
      appBar: AppBar(title: const Text('AI 设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (config != null)
            Text(
              '当前状态：${config.enabled ? '已启用' : '未启用'} · '
              '来源：${config.source == 'workers' ? 'Workers 内置' : '自配'}'
              '${config.workersAiAvailable ? ' · Workers AI 可用' : ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (_note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _note!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 14),
          M3ECard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  M3ETextField(
                    controller: _keyCtrl,
                    label: 'API Key（留空则不修改）',
                    obscureText: true,
                    showPasswordToggle: true,
                  ),
                  const SizedBox(height: 12),
                  M3ETextField(
                    controller: _baseUrlCtrl,
                    label: 'Base URL（留空=清除自配，回退 Workers AI）',
                    keyboardType: TextInputType.url,
                  ),
                  const SizedBox(height: 12),
                  M3ETextField(
                    controller: _modelCtrl,
                    label: '模型名（如 deepseek-chat）',
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: M3EButton.icon(
                          onPressed: _busy ? null : _save,
                          icon: const Icon(Icons.save),
                          label: const Text('保存'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: M3EButton.icon(
                          onPressed: _busy ? null : _test,
                          icon: const Icon(Icons.network_check),
                          label: const Text('连通测试'),
                          style: M3EButtonStyle.outlined,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_testResult != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: M3ECard(
                child: ListTile(
                  leading: Icon(
                    _testResult!.$1 ? Icons.check_circle : Icons.error_outline,
                    color: _testResult!.$1
                        ? Colors.green
                        : Theme.of(context).colorScheme.error,
                  ),
                  title: Text(_testResult!.$1 ? '测试通过' : '测试失败'),
                  subtitle: Text(_testResult!.$2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
