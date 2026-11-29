import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import 'auth_controller.dart';
import 'consent_dialog.dart';

/// 教师登录页（姓名 + 密码）。
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _name = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  Future<void> _prefill() async {
    final store = ref.read(tokenStoreProvider);
    final lastName = await store.lastName();
    final expired = await store.loginExpired();
    if (!mounted) return;
    setState(() {
      if (lastName != null && lastName.isNotEmpty) _name.text = lastName;
      _expired = expired;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    final password = _password.text;
    if (name.isEmpty || password.isEmpty) {
      setState(() => _error = '请输入姓名和密码');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(name, password);
      if (!mounted) return;
      final auth = ref.read(authControllerProvider).value;
      if (auth?.needsConsent == true) {
        await showConsentDialog(context, ref);
        if (!mounted) return;
      }
      context.go('/board');
    } catch (e) {
      setState(() => _error = serverError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                children: [
                  const SizedBox(height: 48),
                  Text(
                    'Ark Class Hub',
                    style: Theme.of(context).textTheme.headlineLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _expired ? '登录已过期，请重新登录（账号已预填）' : '教师登录',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _expired
                              ? Theme.of(context).colorScheme.error
                              : null,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),
                  M3ETextField(
                    controller: _name,
                    label: '姓名',
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).nextFocus(),
                  ),
                  const SizedBox(height: 16),
                  M3ETextField(
                    controller: _password,
                    label: '密码',
                    obscureText: true,
                    showPasswordToggle: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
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
                  const SizedBox(height: 28),
                  M3EButton.icon(
                    onPressed: _busy ? null : _submit,
                    enabled: !_busy,
                    size: M3EButtonSize.md,
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login),
                    label: const Text('登录'),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => context.push('/activate'),
                        child: const Text('激活新账号'),
                      ),
                      TextButton(
                        onPressed: () => context.push('/parent-gate'),
                        child: const Text('家长入口'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                ],
            ),
          ),
        ),
      ),
    );
  }
}
