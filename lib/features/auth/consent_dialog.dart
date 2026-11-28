import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'auth_controller.dart';

/// 协议同意弹窗。登录后 `consent.agreed == false` 时弹出。
Future<void> showConsentDialog(BuildContext context, WidgetRef ref) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => Consumer(
      builder: (context, ref, _) {
        final auth = ref.watch(authControllerProvider).value;
        final version = auth?.consent?.version ?? '';
        final busy = ref.watch(consentBusyProvider);

        return AlertDialog(
          title: const Text('服务协议与隐私政策'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '使用协议已更新至 $version。'
                '同意后才能继续使用 Ark Class Hub。',
              ),
              const SizedBox(height: 8),
              Text(
                '完整内容可在 Web 端「关于」页查看《服务协议》与《隐私政策》。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      Navigator.of(dialogContext).pop();
                      await ref.read(authControllerProvider.notifier).logout();
                    },
              child: const Text('退出登录'),
            ),
            M3EButton.icon(
              onPressed: busy
                  ? null
                  : () async {
                      ref.read(consentBusyProvider.notifier).set(true);
                      try {
                        await ref
                            .read(authControllerProvider.notifier)
                            .agreeConsent();
                      } finally {
                        ref.read(consentBusyProvider.notifier).set(false);
                      }
                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                    },
              icon: const Icon(Icons.check),
              label: const Text('同意并继续'),
              enabled: !busy,
            ),
          ],
        );
      },
    ),
  );
}

/// 协议提交中的临时标志（不入全局状态）。
class ConsentBusy extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final consentBusyProvider =
    NotifierProvider<ConsentBusy, bool>(ConsentBusy.new);
