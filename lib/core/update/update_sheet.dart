import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/update/update_service.dart';

/// 更新流程底部抽屉：版本信息 + 下载进度 + 拉起安装器。
Future<void> showUpdateSheet(BuildContext context, WidgetRef ref) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => Consumer(
      builder: (sheetContext, sheetRef, _) {
        final latest = sheetRef.watch(latestInfoProvider).value;
        if (latest == null) {
          return const SizedBox(height: 160, child: Center(child: Text('暂无版本信息')));
        }
        return _UpdateSheet(latest: latest);
      },
    ),
  );
}

class _UpdateSheet extends ConsumerStatefulWidget {
  const _UpdateSheet({required this.latest});

  final LatestInfo latest;

  @override
  ConsumerState<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends ConsumerState<_UpdateSheet> {
  double? _progress;
  String? _error;
  bool _installing = false;

  Future<void> _start() async {
    setState(() {
      _progress = 0;
      _error = null;
      _installing = true;
    });
    try {
      await downloadAndInstall(
        ref,
        widget.latest,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() => _installing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已拉起安装器，请在系统弹窗中确认安装')),
      );
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = serverError(err);
        _installing = false;
        _progress = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final info = widget.latest;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.system_update,
                  size: 20,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  '更新到 v${info.version}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                if (info.publishedAt != null)
                  Text(
                    info.publishedAt!,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (info.notes.isNotEmpty)
              Text(
                info.notes,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            const SizedBox(height: 16),
            if (_progress != null) ...[
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 8,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${(_progress! * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _installing
                    ? '下载完成，正在拉起安装器…'
                    : '下载中（约 58MB，建议 Wi-Fi）',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ] else ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.download),
                  label: const Text('下载并安装'),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: colorScheme.error, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                '下载失败可重试；安装时如提示「未知来源」，'
                '请在系统设置中允许本应用安装应用。',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
