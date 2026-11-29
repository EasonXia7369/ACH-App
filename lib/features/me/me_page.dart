import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../auth/auth_controller.dart';
import 'account_repository.dart';

/// 我的：账号信息 + 管理/设置入口。
class MePage extends ConsumerStatefulWidget {
  const MePage({super.key});

  @override
  ConsumerState<MePage> createState() => _MePageState();
}

class _MePageState extends ConsumerState<MePage> {
  bool _backendOk = false;

  @override
  void initState() {
    super.initState();
    ref.read(accountRepositoryProvider).healthy().then((ok) {
      if (mounted) setState(() => _backendOk = ok);
    });
  }

  Future<void> _changePassword() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('修改密码'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            M3ETextField(
              controller: oldCtrl,
              label: '当前密码',
              obscureText: true,
              showPasswordToggle: true,
            ),
            const SizedBox(height: 12),
            M3ETextField(
              controller: newCtrl,
              label: '新密码',
              obscureText: true,
              showPasswordToggle: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('修改'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(accountRepositoryProvider)
          .changePassword(oldCtrl.text, newCtrl.text);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('密码已修改')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('修改失败：${serverError(err)}')),
        );
      }
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('退出登录？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('退出'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await ref.read(authControllerProvider.notifier).logout();
      if (mounted) context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider).value;
    final user = auth?.user;
    final roleLabel = switch (user?.role) {
      'admin' => '管理员',
      'student' => '学生（一体机）',
      _ => '教师',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          M3ECard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor:
                        Theme.of(context).colorScheme.primaryContainer,
                    child: Text(
                      (user?.name.isNotEmpty ?? false)
                          ? user!.name.characters.first
                          : '?',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? '-',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        roleLabel,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('管理', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          _NavItem(
            icon: Icons.groups_outlined,
            title: '年级汇总',
            subtitle: '各班出勤对比与当日作业',
            onTap: () => context.push('/grades'),
          ),
          if (user?.isAdmin == true)
            _NavItem(
              icon: Icons.school_outlined,
              title: '校管理',
              subtitle: '教师 / 年级 / 班级 / 邀请码 / 校审计',
              onTap: () => context.push('/school-admin'),
            ),
          if (user?.isAdmin == true && user?.schoolId == null)
            _NavItem(
              icon: Icons.public,
              title: '平台管理',
              subtitle: '学校 / 全局邀请码 / 全部账号 / 班级转让',
              onTap: () => context.push('/super-admin'),
            ),
          _NavItem(
            icon: Icons.people_outline,
            title: '学生管理',
            subtitle: '名单 / 学号 / 身份证尾 / 批量导入',
            onTap: () => context.push('/students'),
          ),
          _NavItem(
            icon: Icons.event_note_outlined,
            title: '值日表',
            subtitle: '按周查看与排班',
            onTap: () => context.push('/duty'),
          ),
          _NavItem(
            icon: Icons.description_outlined,
            title: '周报 / 月报',
            subtitle: '汇总长图 + AI 总结，可直接分享家长群',
            onTap: () => context.push('/report'),
          ),
          _NavItem(
            icon: Icons.tune,
            title: '班级设置',
            subtitle: '改名 / 科目 / 学生密码 / 家长码 / 备份 / 审计',
            onTap: () => context.push('/settings'),
          ),
          _NavItem(
            icon: Icons.table_chart_outlined,
            title: '课程表',
            subtitle: '整周课表编辑 / CSES 导入导出',
            onTap: () => context.push('/timetable'),
          ),
          _NavItem(
            icon: Icons.history,
            title: '撤销历史',
            subtitle: '最近 30 步操作可回退',
            onTap: () => context.push('/undo-history'),
          ),
          const SizedBox(height: 16),
          Text('账号', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          _NavItem(
            icon: Icons.lock_outline,
            title: '修改密码',
            onTap: _changePassword,
          ),
          _NavItem(
            icon: Icons.logout,
            title: '退出登录',
            onTap: _logout,
            destructive: true,
          ),
          const SizedBox(height: 16),
          Text('状态', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          _NavItem(
            icon: Icons.info_outline,
            title: '关于 Ark Class Hub',
            subtitle: '版本 / 后端健康 / 版权',
            onTap: () => context.push('/about'),
          ),
          _NavItem(
            icon: Icons.wifi_tethering,
            title: '后端服务',
            subtitle: _backendOk ? '已连接 arkapi.macrostar.top' : '未连接',
            onTap: null,
            trailing: Icon(
              _backendOk ? Icons.check_circle : Icons.error_outline,
              color: _backendOk ? Colors.green : Colors.red,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: M3ECard(
        onPressed: onTap,
        child: ListTile(
          leading: Icon(icon, color: color),
          title: Text(title, style: TextStyle(color: color)),
          subtitle: subtitle == null ? null : Text(subtitle!),
          trailing: trailing ??
              (onTap == null
                  ? null
                  : Icon(
                      Icons.chevron_right,
                      color: Theme.of(context).colorScheme.outline,
                    )),
        ),
      ),
    );
  }
}
