import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'settings_repository.dart';

/// 班级审计日志（最近 200 条）。
class AuditPage extends ConsumerWidget {
  const AuditPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(auditLogsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('审计日志')),
      body: logs.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (list) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(auditLogsProvider),
          child: list.isEmpty
              ? ListView(
                  children: const [
                    SizedBox(height: 120),
                    Center(child: Text('暂无日志')),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final log = list[i];
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 2),
                      title: Text(
                        '${log.action}${log.detail == null || log.detail!.isEmpty ? '' : ' · ${log.detail}'}',
                      ),
                      subtitle: Text(
                        '${log.ts.substring(0, 19).replaceAll('T', ' ')} · ${log.actor}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
