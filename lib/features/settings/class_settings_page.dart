import 'dart:io';

import 'package:file_picker/file_picker.dart' as fp;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/api/api_client.dart';
import '../board/board_providers.dart';
import '../class/class_providers.dart';
import '../messages/messages_repository.dart' show quickPhrasesProvider;
import 'settings_repository.dart';

/// 班级设置：基本信息 / 科目 / 学生密码 / 快捷短语 / 寄语 / 家长视图 / 数据 / 审计。
class ClassSettingsPage extends ConsumerStatefulWidget {
  const ClassSettingsPage({super.key});

  @override
  ConsumerState<ClassSettingsPage> createState() => _ClassSettingsPageState();
}

class _ClassSettingsPageState extends ConsumerState<ClassSettingsPage> {
  final _nameCtrl = TextEditingController();
  final _gradeCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _phrasesCtrl = TextEditingController();
  final _subjectsCtrl = TextEditingController();
  final _catsCtrl = TextEditingController();
  final _maxLenCtrl = TextEditingController();
  final _refreshCtrl = TextEditingController();
  bool _hitokoto = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _gradeCtrl.dispose();
    _passCtrl.dispose();
    _phrasesCtrl.dispose();
    _subjectsCtrl.dispose();
    _catsCtrl.dispose();
    _maxLenCtrl.dispose();
    _refreshCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    _nameCtrl.text = cls.name;
    _gradeCtrl.text = cls.grade ?? '';
    _subjectsCtrl.text = cls.subjects.join(',');
    try {
      final phrases = await ref.read(quickPhrasesProvider.future);
      if (!mounted) return;
      setState(() => _phrasesCtrl.text = phrases.join('\n'));
    } catch (_) {}
    try {
      final config = await ref.read(quoteConfigProvider.future);
      if (!mounted) return;
      setState(() {
        _hitokoto = config.source == 'hitokoto';
        _catsCtrl.text = config.cats.join(',');
        _maxLenCtrl.text = config.maxLength == 0 ? '' : '${config.maxLength}';
        _refreshCtrl.text =
            config.refreshMinutes == 0 ? '' : '${config.refreshMinutes}';
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cls = ref.watch(currentClassProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('班级设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _SectionCard(
            title: '基本信息',
            child: Column(
              children: [
                M3ETextField(controller: _nameCtrl, label: '班级名称'),
                const SizedBox(height: 10),
                M3ETextField(controller: _gradeCtrl, label: '年级（按名称自动创建）'),
                const SizedBox(height: 10),
                M3EButton.icon(
                  onPressed: _busy ? null : _saveBasic,
                  icon: const Icon(Icons.save),
                  label: const Text('保存'),
                ),
              ],
            ),
          ),
          _SectionCard(
            title: '科目（逗号分隔，每项 ≤8 字）',
            child: Column(
              children: [
                M3ETextField(
                  controller: _subjectsCtrl,
                  label: '科目列表',
                  placeholder: '语文,数学,英语',
                ),
                const SizedBox(height: 10),
                M3EButton.icon(
                  onPressed: _busy ? null : _saveSubjects,
                  icon: const Icon(Icons.save),
                  label: const Text('保存科目'),
                ),
              ],
            ),
          ),
          _SectionCard(
            title: '一体机学生密码',
            child: Column(
              children: [
                M3ETextField(
                  controller: _passCtrl,
                  label: '新密码（留空则不修改）',
                  obscureText: true,
                  showPasswordToggle: true,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: M3EButton.icon(
                        onPressed: _busy ? null : () => _savePass(set: true),
                        icon: const Icon(Icons.key),
                        label: const Text('设置密码'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: M3EButton.icon(
                        onPressed: _busy ? null : () => _savePass(set: false),
                        icon: const Icon(Icons.key_off),
                        label: const Text('清除密码'),
                        style: M3EButtonStyle.outlined,
                      ),
                    ),
                  ],
                ),
                const Text(
                  '改密会踢掉该班全部一体机会话。',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          _SectionCard(
            title: '快捷短语（每行一条，≤20 条）',
            child: Column(
              children: [
                TextField(
                  controller: _phrasesCtrl,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: '请交作业\n眼保健操\n放学排队',
                  ),
                ),
                const SizedBox(height: 10),
                M3EButton.icon(
                  onPressed: _busy ? null : _savePhrases,
                  icon: const Icon(Icons.save),
                  label: const Text('保存短语'),
                ),
              ],
            ),
          ),
          _SectionCard(
            title: '每日寄语来源',
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _hitokoto,
                  title: const Text('使用一言（hitokoto）'),
                  subtitle: const Text('关闭则使用内置寄语池'),
                  onChanged: (v) => setState(() => _hitokoto = v),
                ),
                if (_hitokoto) ...[
                  M3ETextField(
                    controller: _catsCtrl,
                    label: '分类（a动画 b漫画 c文学 d诗词…逗号分隔，留空不限）',
                  ),
                  const SizedBox(height: 10),
                  M3ETextField(
                    controller: _maxLenCtrl,
                    label: '最长字数（10~100，留空默认）',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 10),
                  M3ETextField(
                    controller: _refreshCtrl,
                    label: '刷新间隔分钟（≥5，0=每日一换）',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 10),
                ],
                M3EButton.icon(
                  onPressed: _busy ? null : _saveQuoteSource,
                  icon: const Icon(Icons.save),
                  label: const Text('保存寄语设置'),
                ),
              ],
            ),
          ),
          _SectionCard(
            title: '家长视图',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('班级码：${cls?.classCode ?? '-'}'),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: M3EButton.icon(
                        onPressed: _busy ? null : _createParentLink,
                        icon: const Icon(Icons.link),
                        label: const Text('生成/复制家长链接'),
                        size: M3EButtonSize.sm,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: M3EButton.icon(
                        onPressed: _busy ? null : _resetClassCode,
                        icon: const Icon(Icons.refresh),
                        label: const Text('重置班级码'),
                        size: M3EButtonSize.sm,
                        style: M3EButtonStyle.outlined,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _SectionCard(
            title: '数据与日志',
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('审计日志'),
                  subtitle: const Text('班级操作留痕（最近 200 条）'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/settings/audit'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.cloud_download_outlined),
                  title: const Text('备份班级数据'),
                  subtitle: const Text('导出全量 JSON 并分享'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : _backup,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.restore),
                  title: const Text('恢复备份'),
                  subtitle: const Text('从备份 JSON 覆盖恢复（不可撤销）'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : _restoreBackup,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.qr_code),
                  title: const Text('家长二维码'),
                  subtitle: const Text('展示家长视图入口码，扫码即达'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _showParentQr,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveBasic() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(settingsRepositoryProvider).renameClass(
            cls.id,
            name: _nameCtrl.text.trim(),
            grade: _gradeCtrl.text.trim().isEmpty ? null : _gradeCtrl.text.trim(),
          );
      ref.invalidate(classesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已保存')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePass({required bool set}) async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(set ? '设置学生密码？' : '清除学生密码？'),
        content: const Text('该班全部一体机会话将被强制下线。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .setStudentPass(cls.id, set ? _passCtrl.text.trim() : null);
      if (mounted) {
        setState(() => _passCtrl.clear());
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已保存')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final picked = await fp.FilePicker.pickFiles(
      type: fp.FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked.isEmpty) return;
    final file = picked.single;
    if (file.path == null) return;
    final cls = ref.read(currentClassProvider);
    if (cls == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('确认恢复备份？'),
        content: Text(
          '将用 ${file.name} 覆盖「${cls.name}」的学生/考勤/请假/作业/值日数据。\n'
          '此操作不可撤销，仅使用与班级匹配的备份文件。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('恢复'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final text = await File(file.path!).readAsString();
      if (!mounted) return;
      await ref.read(settingsRepositoryProvider).restore(cls.id, text);
      ref.invalidate(classesProvider);
      ref.invalidate(classDetailProvider);
      ref.invalidate(boardDataProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('恢复完成')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('恢复失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showParentQr() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    setState(() => _busy = true);
    String key = '';
    String code = cls.classCode ?? '';
    try {
      final link =
          await ref.read(settingsRepositoryProvider).createParentLink(cls.id);
      key = link.key;
      code = link.code;
    } catch (_) {
      // 拿不到新 key 时退回展示班级码
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${cls.name} · 家长视图'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (key.isNotEmpty)
              QrImageView(
                data: 'https://ach.macrostar.top/parent/$key',
                size: 220,
                backgroundColor: Colors.white,
              )
            else
              const Text('生成链接失败，仅展示班级码'),
            const SizedBox(height: 12),
            SelectableText(
              key.isEmpty
                  ? '班级码 $code'
                  : 'https://ach.macrostar.top/parent/$key\n班级码 $code',
              textAlign: TextAlign.center,
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveSubjects() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final subjects = _subjectsCtrl.text
        .split(RegExp(r'[,，、\n]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    setState(() => _busy = true);
    try {
      await ref.read(settingsRepositoryProvider).setSubjects(cls.id, subjects);
      ref.invalidate(classesProvider);
      ref.invalidate(classDetailProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('科目已保存')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveQuoteSource() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final cats = _catsCtrl.text
        .split(RegExp(r'[,，、\s]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    var maxLength = int.tryParse(_maxLenCtrl.text.trim()) ?? 0;
    if (maxLength != 0 && (maxLength < 10 || maxLength > 100)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('最长字数需在 10~100 之间')),
        );
      }
      return;
    }
    var refresh = int.tryParse(_refreshCtrl.text.trim()) ?? 0;
    if (refresh != 0 && refresh < 5) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('刷新间隔至少 5 分钟')),
        );
      }
      return;
    }
    setState(() => _busy = true);
    try {
      final current = await ref.read(quoteConfigProvider.future);
      await ref.read(settingsRepositoryProvider).saveQuoteConfig(
            cls.id,
            current.copyWith(
              source: _hitokoto ? 'hitokoto' : 'builtin',
              cats: cats,
              maxLength: _hitokoto ? maxLength : 0,
              refreshMinutes: _hitokoto ? refresh : 0,
            ),
          );
      ref.invalidate(quoteConfigProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('寄语设置已保存')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _savePhrases() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    final phrases = _phrasesCtrl.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(20)
        .toList();
    setState(() => _busy = true);
    try {
      await ref.read(settingsRepositoryProvider).saveQuickPhrases(cls.id, phrases);
      ref.invalidate(quickPhrasesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('已保存')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createParentLink() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    setState(() => _busy = true);
    try {
      final link =
          await ref.read(settingsRepositoryProvider).createParentLink(cls.id);
      if (!mounted) return;
      await Clipboard.setData(
        ClipboardData(text: 'https://ach.macrostar.top/parent/${link.key}'),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('家长链接已复制（班级码 ${link.code}）')),
      );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetClassCode() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    setState(() => _busy = true);
    try {
      final code =
          await ref.read(settingsRepositoryProvider).resetClassCode(cls.id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('新班级码：$code')));
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backup() async {
    final cls = ref.read(currentClassProvider);
    if (cls == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(settingsRepositoryProvider).shareBackup(cls.id, cls.name);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('备份失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: M3ECard(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
