import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/undo.dart';
import '../../core/utils/dates.dart';
import '../board/board_providers.dart';
import '../class/class_providers.dart';
import 'leaves_repository.dart';
import 'models.dart';

/// 请假审批页：待审批优先（服务端排序），支持登记/批/驳/删。
class LeavesPage extends ConsumerWidget {
  const LeavesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaves = ref.watch(leavesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('请假审批')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('登记请假'),
      ),
      body: leaves.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (list) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(leavesProvider),
          child: list.isEmpty
              ? ListView(
                  children: const [
                    SizedBox(height: 120),
                    Center(child: Text('暂无请假单')),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _LeaveCard(leave: list[i]),
                ),
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final detail = ref.read(classDetailProvider).value;
    if (detail == null) return;
    final students = detail.students.where((s) => s.active).toList();
    if (students.isEmpty) return;

    final result = await showDialog<(int, DateTime, DateTime, String)>(
      context: context,
      builder: (dialogContext) {
        int? studentId;
        var from = DateTime.now();
        var to = DateTime.now();
        final reason = TextEditingController();
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            Future<void> pickDate({required bool isFrom}) async {
              final picked = await showDatePicker(
                context: dialogContext,
                initialDate: isFrom ? from : (to.isBefore(from) ? from : to),
                firstDate: DateTime.now().subtract(const Duration(days: 30)),
                lastDate: DateTime.now().add(const Duration(days: 180)),
              );
              if (picked != null) {
                setState(() => isFrom ? from = picked : to = picked);
              }
            }

            return AlertDialog(
              title: const Text('登记请假'),
              content: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: studentId,
                      decoration: const InputDecoration(labelText: '学生'),
                      items: [
                        for (final s in students)
                          DropdownMenuItem(
                            value: s.id,
                            child: Text('${s.seq}. ${s.name}'),
                          ),
                      ],
                      onChanged: (v) => setState(() => studentId = v),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => pickDate(isFrom: true),
                            child: InputDecorator(
                              decoration:
                                  const InputDecoration(labelText: '从'),
                              child: Text(formatDate(from)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () => pickDate(isFrom: false),
                            child: InputDecorator(
                              decoration:
                                  const InputDecoration(labelText: '到'),
                              child: Text(formatDate(to)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    M3ETextField(controller: reason, label: '事由（可选）'),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: studentId == null
                      ? null
                      : () => Navigator.of(dialogContext).pop(
                            (studentId!, from, to, reason.text.trim()),
                          ),
                  child: const Text('登记（直接生效）'),
                ),
              ],
            );
          },
        );
      },
    );
    if (result == null) return;

    final (studentId, from, to, reason) = result;
    final finalTo = to.isBefore(from) ? from : to;
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      final leaveId = await ref.read(leavesRepositoryProvider).create(
            cls.id,
            studentId: studentId,
            fromDay: formatDate(from),
            toDay: formatDate(finalTo),
            reason: reason,
          );
      final detail = ref.read(classDetailProvider).value;
      final studentName = detail?.students
          .where((s) => s.id == studentId)
          .map((s) => s.name)
          .firstOrNull;
      ref.read(undoManagerProvider.notifier).push(
        '登记请假 · ${studentName ?? '学生'} $from',
        () async {
          await ref.read(leavesRepositoryProvider).delete(cls.id, leaveId);
          ref.invalidate(leavesProvider);
          ref.invalidate(boardDataProvider);
        },
        kind: 'leave',
      );
      ref.invalidate(leavesProvider);
      ref.invalidate(boardDataProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('登记失败：${serverError(err)}')));
      }
    }
  }
}

class _LeaveCard extends ConsumerWidget {
  const _LeaveCard({required this.leave});

  final Leave leave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (statusLabel, statusColor) = switch (leave.status) {
      'approved' => ('已批准', Colors.green),
      'rejected' => ('已驳回', Colors.red),
      _ => ('待审批', Colors.orange),
    };

    return M3ECard(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  leave.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 12,
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Spacer(),
                if (leave.decidedByName != null)
                  Text(
                    '处理人：${leave.decidedByName}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text('${leave.fromDay} ~ ${leave.toDay}'),
            if (leave.reason != null && leave.reason!.isNotEmpty)
              Text(
                leave.reason!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (leave.isPending) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: M3EButton.icon(
                      onPressed: () => _decide(context, ref, approve: true),
                      icon: const Icon(Icons.check),
                      label: const Text('批准'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: M3EButton.icon(
                      onPressed: () => _decide(context, ref, approve: false),
                      icon: const Icon(Icons.close),
                      label: const Text('驳回'),
                      style: M3EButtonStyle.outlined,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, ref),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(context, ref),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref, {
    required bool approve,
  }) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    try {
      await ref
          .read(leavesRepositoryProvider)
          .decide(cls.id, leave.id, approve: approve);
      ref.invalidate(leavesProvider);
      ref.invalidate(boardDataProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('操作失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('删除 ${leave.name} 的请假单？'),
        content: Text(
          leave.isApproved ? '已批准的请假单删除后会回滚其生成的考勤记录。' : '删除后无法恢复。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(leavesRepositoryProvider).delete(cls.id, leave.id);
      // 撤销=重建（教师登记直接 approved；原单若 pending 则恢复后仍待审批）。
      ref.read(undoManagerProvider.notifier).push(
        '删除请假单 · ${leave.name}',
        () async {
          await ref.read(leavesRepositoryProvider).create(
                cls.id,
                studentId: leave.studentId,
                fromDay: leave.fromDay,
                toDay: leave.toDay,
                reason: leave.reason,
              );
          ref.invalidate(leavesProvider);
          ref.invalidate(boardDataProvider);
        },
        kind: 'leave',
      );
      ref.invalidate(leavesProvider);
      ref.invalidate(boardDataProvider);
    } catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('删除失败：${serverError(err)}')));
      }
    }
  }
}
