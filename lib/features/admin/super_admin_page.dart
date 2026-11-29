import 'dart:io';

import 'package:file_picker/file_picker.dart' as fp;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import 'admin_repository.dart';
import 'models.dart';

/// 平台超管页：学校 / 全局邀请码 / 全部账号 / 班级转让。
class SuperAdminPage extends ConsumerStatefulWidget {
  const SuperAdminPage({super.key});

  @override
  ConsumerState<SuperAdminPage> createState() => _SuperAdminPageState();
}

class _SuperAdminPageState extends ConsumerState<SuperAdminPage> {
  bool _busy = false;
  List<SchoolInfo>? _schools;
  List<InviteCode>? _invites;
  List<TeacherAccount>? _users;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final repo = ref.read(adminRepositoryProvider);
    try {
      final schools = await repo.adminSchools();
      final invites = await repo.adminInvites();
      final users = await repo.adminUsers();
      if (!mounted) return;
      setState(() {
        _schools = schools;
        _invites = invites;
        _users = users;
      });
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('加载失败：${serverError(err)}')));
      }
    }
  }

  Future<String?> _textInputDialog(
    String title, {
    String label = '',
    bool obscure = false,
  }) async {
    final ctrl = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: M3ETextField(
          controller: ctrl,
          label: label,
          obscureText: obscure,
          showPasswordToggle: obscure,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(ctrl.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    return (value == null || value.isEmpty) ? null : value;
  }

  Future<void> _run(Future<void> Function() action, String successText) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _reload();
      if (!mounted) return;
      if (successText.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successText)));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('操作失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createSchool() async {
    final name = await _textInputDialog('新建学校', label: '学校名');
    if (name == null) return;
    final adminName =
        await _textInputDialog('首任校管理员账号名', label: '管理员账号名');
    if (adminName == null) return;
    final password =
        await _textInputDialog('管理员初始密码', label: '密码（≥8 位）', obscure: true);
    if (password == null) return;
    await _run(
      () => ref
          .read(adminRepositoryProvider)
          .createSchool(name, adminName: adminName, adminPassword: password),
      '学校 $name 已创建',
    );
  }

  Future<void> _newInvite() async {
    final role = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('邀请码角色'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop('teacher'),
            child: const Text('教师'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop('admin'),
            child: const Text('管理员'),
          ),
        ],
      ),
    );
    if (role == null) return;
    InviteCode? created;
    await _run(
      () async {
        created = await ref
            .read(adminRepositoryProvider)
            .createAdminInvite(role: role);
      },
      '',
    );
    if (created != null && mounted) {
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('邀请码'),
          content: SelectableText(
            created!.code,
            style: Theme.of(dialogContext).textTheme.headlineMedium,
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: created!.code));
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: const Text('复制并关闭'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _resetPassword(TeacherAccount u) async {
    final password = await _textInputDialog(
      '重置 ${u.name} 的密码',
      label: '新密码（≥8 位）',
      obscure: true,
    );
    if (password == null) return;
    await _run(
      () => ref.read(adminRepositoryProvider).resetAnyPassword(u.id, password),
      '已重置并强制下线',
    );
  }

  Future<void> _transferClass(AdminClassInfo? _) async {
    // 班级列表来自校 overview；超管页用 schools 列表无班级——简化为按班级 id 操作。
    final classIdStr = await _textInputDialog('班级转让', label: '班级 ID（数字）');
    if (classIdStr == null) return;
    final classId = int.tryParse(classIdStr);
    if (classId == null) return;
    final teacherIdStr = await _textInputDialog('转让给教师', label: '教师 ID（数字）');
    if (teacherIdStr == null) return;
    final teacherId = int.tryParse(teacherIdStr);
    if (teacherId == null) return;
    await _run(
      () => ref.read(adminRepositoryProvider).transferClass(classId, teacherId),
      '班级已转让',
    );
  }

  Future<void> _importLegacy() async {
    final picked = await fp.FilePicker.pickFiles(
      type: fp.FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked.isEmpty) return;
    final file = picked.single;
    if (file.path == null) return;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认导入旧数据？'),
        content: Text('将解析 ${file.name} 并写入为演示班级数据。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('导入'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      () async {
        final text = await File(file.path!).readAsString();
        await ref.read(adminRepositoryProvider).importLegacy(text);
      },
      '旧数据已导入',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('平台管理')),
      body: _schools == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  _Section(
                    title: '学校',
                    action: TextButton.icon(
                      onPressed: _busy ? null : _createSchool,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('新建（含首任管理员）'),
                    ),
                    child: Column(
                      children: [
                        for (final s in _schools!)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.school_outlined),
                            title: Text(s.name),
                            subtitle: Text(
                              '${s.classCount} 个班 · ${s.teacherCount} 位教师',
                            ),
                          ),
                      ],
                    ),
                  ),
                  _Section(
                    title: '全局邀请码',
                    action: TextButton.icon(
                      onPressed: _busy ? null : _newInvite,
                      icon: const Icon(Icons.vpn_key, size: 18),
                      label: const Text('发放'),
                    ),
                    child: _invites!.isEmpty
                        ? const Text('暂无邀请码')
                        : Column(
                            children: [
                              for (final invite in _invites!.take(10))
                                ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.vpn_key_outlined),
                                  title: Text(invite.code),
                                  subtitle: Text(
                                    '${invite.role == 'admin' ? '管理员' : '教师'}'
                                    ' · 有效至 ${invite.expiresAt?.substring(0, 10) ?? '-'}',
                                  ),
                                ),
                            ],
                          ),
                  ),
                  _Section(
                    title: '全部账号',
                    child: Column(
                      children: [
                        for (final u in _users!)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.person_outline),
                            title: Text(u.name),
                            subtitle: Text(
                              '${u.role == 'admin' ? '管理员' : '教师'}'
                              '${u.schoolName == null ? ' · 平台' : ' · ${u.schoolName}'}',
                            ),
                            trailing: TextButton(
                              onPressed: _busy ? null : () => _resetPassword(u),
                              child: const Text('重置密码'),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _Section(
                    title: '班级转让',
                    action: TextButton(
                      onPressed: _busy ? null : () => _transferClass(null),
                      child: const Text('按 ID 转让'),
                    ),
                    child: const Text(
                      '输入班级 ID 与目标教师 ID 完成转让（班级列表可在校管理或班级名下查看）。',
                    ),
                  ),
                  _Section(
                    title: '旧数据导入',
                    action: TextButton(
                      onPressed: _busy ? null : _importLegacy,
                      child: const Text('选择导出 JSON'),
                    ),
                    child: const Text(
                      '上传旧考勤 demo 的导出 JSON，导入为演示班级数据。',
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  ?action,
                ],
              ),
              const SizedBox(height: 6),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
