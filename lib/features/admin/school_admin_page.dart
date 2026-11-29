import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import 'admin_repository.dart';
import 'models.dart';

/// 校管理页：教师账号 / 年级班级 / 邀请码 / 校审计。
class SchoolAdminPage extends ConsumerStatefulWidget {
  const SchoolAdminPage({super.key});

  @override
  ConsumerState<SchoolAdminPage> createState() => _SchoolAdminPageState();
}

class _SchoolAdminPageState extends ConsumerState<SchoolAdminPage> {
  bool _busy = false;
  List<TeacherAccount>? _teachers;
  List<GradeAdminInfo>? _grades;
  List<AdminClassInfo>? _classes;
  List<InviteCode>? _invites;
  List<Map<String, dynamic>>? _audit;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final repo = ref.read(adminRepositoryProvider);
    try {
      final (teachers, grades, classes) = await repo.schoolOverview();
      final invites = await repo.schoolInvites();
      final audit = await repo.schoolAudit();
      if (!mounted) return;
      setState(() {
        _teachers = teachers;
        _grades = grades;
        _classes = classes;
        _invites = invites;
        _audit = audit;
      });
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('加载失败：${serverError(err)}')));
      }
    }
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
            onPressed: () =>
                Navigator.of(dialogContext).pop(ctrl.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    return (value == null || value.isEmpty) ? null : value;
  }

  Future<void> _createTeacher() async {
    final name = await _textInputDialog('新建教师账号', label: '姓名');
    if (name == null) return;
    final password = await _textInputDialog('设置初始密码', label: '密码（≥8 位）', obscure: true);
    if (password == null) return;
    await _run(
      () => ref.read(adminRepositoryProvider).createSchoolTeacher(name, password),
      '教师 $name 已创建',
    );
  }

  Future<void> _createGrade() async {
    final name = await _textInputDialog('新建年级', label: '年级名（如：高一）');
    if (name == null) return;
    await _run(
      () => ref.read(adminRepositoryProvider).createSchoolGrade(name),
      '年级 $name 已创建',
    );
  }

  Future<void> _createClass() async {
    final name = await _textInputDialog('新建班级', label: '班级名（如：高一1班）');
    if (name == null) return;
    final teachers = _teachers;
    if (teachers == null || teachers.isEmpty) return;
    if (!mounted) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('选班主任'),
        children: [
          for (final t in teachers)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(t.id),
              child: Text(t.name),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await _run(
      () => ref
          .read(adminRepositoryProvider)
          .createSchoolClass(name: name, teacherId: picked),
      '班级 $name 已创建',
    );
  }

  Future<void> _newInvite() async {
    await _run(
      () => ref.read(adminRepositoryProvider).createSchoolInvite(),
      '',
    );
    final invites = _invites;
    if (invites != null && invites.isNotEmpty) {
      _showCodeDialog(invites.first.code);
    }
  }

  Future<void> _resetPassword(TeacherAccount t) async {
    final password = await _textInputDialog(
      '重置 ${t.name} 的密码',
      label: '新密码（≥8 位）',
      obscure: true,
    );
    if (password == null) return;
    await _run(
      () => ref
          .read(adminRepositoryProvider)
          .resetSchoolTeacherPassword(t.id, password),
      '已重置并强制下线',
    );
  }

  Future<void> _setDirectors(GradeAdminInfo grade) async {
    final teachers = _teachers;
    if (teachers == null) return;
    final selected = {...grade.directorIds};
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: Text('设置 ${grade.name} 年级主任'),
          content: SizedBox(
            width: 320,
            height: 320,
            child: ListView(
              children: [
                for (final t in teachers)
                  CheckboxListTile(
                    value: selected.contains(t.id),
                    title: Text(t.name),
                    onChanged: (v) => setState(() {
                      v == true ? selected.add(t.id) : selected.remove(t.id);
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _run(
      () => ref
          .read(adminRepositoryProvider)
          .setGradeDirectors(grade.id, selected.toList()),
      '年级主任已更新',
    );
  }

  void _showCodeDialog(String code) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('邀请码'),
        content: SelectableText(
          code,
          style: Theme.of(dialogContext).textTheme.headlineMedium,
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
            },
            child: const Text('复制并关闭'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final busy = _busy;

    return Scaffold(
      appBar: AppBar(title: const Text('校管理')),
      body: _teachers == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  _AdminSection(
                    title: '教师账号',
                    action: TextButton.icon(
                      onPressed: busy ? null : _createTeacher,
                      icon: const Icon(Icons.person_add, size: 18),
                      label: const Text('新建'),
                    ),
                    child: Column(
                      children: [
                        for (final t in _teachers!)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.person_outline),
                            title: Text(t.name),
                            subtitle: Text(
                              '负责 ${t.classCount} 个班',
                            ),
                            trailing: TextButton(
                              onPressed: busy ? null : () => _resetPassword(t),
                              child: const Text('重置密码'),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _AdminSection(
                    title: '年级',
                    action: TextButton.icon(
                      onPressed: busy ? null : _createGrade,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('新建'),
                    ),
                    child: Column(
                      children: [
                        for (final g in _grades!)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.layers_outlined),
                            title: Text(g.name),
                            subtitle: Text(
                              g.directors.isEmpty
                                  ? '未设年级主任'
                                  : '主任：${g.directors.join('、')}',
                            ),
                            trailing: TextButton(
                              onPressed: busy ? null : () => _setDirectors(g),
                              child: const Text('设主任'),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _AdminSection(
                    title: '班级',
                    action: TextButton.icon(
                      onPressed: busy ? null : _createClass,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('新建'),
                    ),
                    child: Column(
                      children: [
                        for (final c in _classes!)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.class_outlined),
                            title: Text(c.name),
                            subtitle: Text(
                              '${c.teacherName ?? '未设班主任'} · ${c.studentCount} 人',
                            ),
                          ),
                      ],
                    ),
                  ),
                  _AdminSection(
                    title: '教师邀请码',
                    action: TextButton.icon(
                      onPressed: busy ? null : _newInvite,
                      icon: const Icon(Icons.vpn_key, size: 18),
                      label: const Text('发放'),
                    ),
                    child: _invites == null || _invites!.isEmpty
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
                                    '${invite.role} · 有效至 ${invite.expiresAt?.substring(0, 10) ?? '-'}',
                                  ),
                                ),
                            ],
                          ),
                  ),
                  _AdminSection(
                    title: '校审计日志（最近 200 条）',
                    child: Column(
                      children: [
                        for (final log in (_audit ?? const []).take(30))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${log['action'] ?? ''} · ${log['detail'] ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${(log['ts'] as String?)?.substring(0, 19).replaceAll('T', ' ') ?? ''} · ${log['actor_name'] ?? log['actor'] ?? ''}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _AdminSection extends StatelessWidget {
  const _AdminSection({required this.title, required this.child, this.action});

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
