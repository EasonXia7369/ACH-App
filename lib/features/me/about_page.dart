import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/constants.dart';
import '../me/account_repository.dart';

/// 关于页：品牌 / 版本 / 后端健康。
class AboutPage extends ConsumerStatefulWidget {
  const AboutPage({super.key});

  @override
  ConsumerState<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends ConsumerState<AboutPage> {
  bool _healthy = false;
  String _version = '-';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ok = await ref.read(accountRepositoryProvider).healthy();
    if (!mounted) return;
    setState(() => _healthy = ok);
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _version = '${info.version} (${info.buildNumber})');
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('关于')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 24),
          Text(
            '方舟班级中心',
            style: Theme.of(context).textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
          Text(
            'ARK CLASS HUB',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  letterSpacing: 6,
                  color: Theme.of(context).colorScheme.primary,
                ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          ListTile(
            leading: const Icon(Icons.tag),
            title: const Text('版本'),
            trailing: Text(_version),
          ),
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: const Text('后端服务'),
            subtitle: const Text(kApiBase),
            trailing: Icon(
              _healthy ? Icons.check_circle : Icons.error_outline,
              color: _healthy ? Colors.green : Colors.red,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.link_outlined),
            title: const Text('Web 端'),
            subtitle: const Text('ach.macrostar.top'),
          ),
          const SizedBox(height: 24),
          Text(
            '© 2024-2026 MacroSTAR Studio',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          Text(
            '让班级事务一目了然',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
