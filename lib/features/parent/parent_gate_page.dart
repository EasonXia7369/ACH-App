import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import 'parent_repository.dart';

/// 家长入口：输 6 位班级码进入家长视图（公开，无需教师账号）。
class ParentGatePage extends ConsumerStatefulWidget {
  const ParentGatePage({super.key});

  @override
  ConsumerState<ParentGatePage> createState() => _ParentGatePageState();
}

class _ParentGatePageState extends ConsumerState<ParentGatePage> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _enter() async {
    final code = _code.text.trim();
    if (code.length != 6 || int.tryParse(code) == null) {
      setState(() => _error = '请输入 6 位数字班级码');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(parentRepositoryProvider).lookup(code);
      if (!mounted) return;
      await ref
          .read(parentSessionProvider.notifier)
          .save(result.key, null);
      if (!mounted) return;
      context.push('/parent/${result.key}');
    } catch (e) {
      setState(() => _error = serverError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('家长入口')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
                const SizedBox(height: 32),
                Text(
                  '查看孩子的班级动态',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  '输入班级码进入（可向班主任索取，或扫描班级二维码）。',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),
                M3ETextField(
                  controller: _code,
                  label: '6 位班级码',
                  keyboardType: TextInputType.number,
                  onSubmitted: (_) => _enter(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                M3EButton.icon(
                  onPressed: _busy ? null : _enter,
                  enabled: !_busy,
                  size: M3EButtonSize.md,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.family_restroom),
                  label: const Text('进入'),
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => context.go('/login'),
                  child: const Text('我是教师，返回登录'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
