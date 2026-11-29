import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../class/models.dart' show kSlotLabels, kStatusLabels;
import 'parent_repository.dart';

/// 家长首页：今日（作业/课程/出勤/周统计）+ 成绩 + 留言，双 tab 区。
class ParentHomePage extends ConsumerStatefulWidget {
  const ParentHomePage({super.key, required this.keyId});

  final String keyId;

  @override
  ConsumerState<ParentHomePage> createState() => _ParentHomePageState();
}

class _ParentHomePageState extends ConsumerState<ParentHomePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 3, vsync: this)
    ..addListener(() => mounted ? setState(() {}) : null);
  final _msgCtrl = TextEditingController();
  bool _sending = false;
  String _relation = '爸爸';
  bool _consentShown = false;

  @override
  void dispose() {
    _tab.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _bind(ParentSession session, String key) async {
    final tail = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('绑定我的孩子'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '输入孩子身份证后六位（5 位数字 + 1 位数字或 X），'
              '仅班内比对，不会保存证件号。',
              style: Theme.of(dialogContext).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            M3ETextField(
              controller: tail,
              label: '身份证后六位（如 12345X）',
              maxLength: 6,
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
            child: const Text('绑定'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final value = tail.text.trim().toUpperCase();
    if (!RegExp(r'^\d{5}[\dX]$').hasMatch(value)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('格式不对：5 位数字 + 1 位数字或 X')),
        );
      }
      return;
    }
    try {
      final repo = ref.read(parentRepositoryProvider);
      final (token, student, consent) = await repo.bind(key, value);
      if (!mounted) return;
      await session.save(key, token);
      ref.invalidate(parentHomeProvider);
      ref.invalidate(parentExamsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已绑定 ${student.name}')),
        );
      }
      if (consent != null && !(consent.agreed)) {
        setState(() => _consentShown = false);
      }
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('绑定失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _agreeConsent(String key, String ptk, String version) async {
    try {
      await ref.read(parentRepositoryProvider).agreeConsent(key, ptk, version);
      ref.invalidate(parentHomeProvider);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('失败：${serverError(err)}')));
      }
    }
  }

  Future<void> _send(String key, String? ptk) async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    if (ptk == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先绑定孩子后再留言')),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(parentRepositoryProvider).sendMessage(
            key,
            ptk,
            body: text,
            relation: _relation,
          );
      _msgCtrl.clear();
      ref.invalidate(parentThreadProvider);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('发送失败：${serverError(err)}')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(parentSessionProvider);
    final home = ref.watch(parentHomeProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          home.value?.className ?? '家长视图',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: '退出家长模式',
            onPressed: () async {
              await ref.read(parentSessionProvider.notifier).clear();
              if (context.mounted) context.go('/login');
            },
          ),
        ],
      ),
      floatingActionButton: _tab.index == 2
          ? FloatingActionButton.extended(
              onPressed: (session == null || _sending)
                  ? null
                  : () => _send(session.$1, session.$2),
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send),
              label: const Text('留言'),
            )
          : null,
      body: home.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (data) {
          // 协议同意
          final consent = data.consent;
          if (consent != null &&
              !consent.agreed &&
              session?.$2 != null &&
              !_consentShown) {
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              if (!mounted) return;
              setState(() => _consentShown = true);
              await showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('服务协议与隐私政策'),
                  content: Text(
                    '使用协议已更新至 ${consent.version}，同意后才能继续使用家长视图。'
                    '完整内容见 Web 端《服务协议》与《隐私政策》。',
                  ),
                  actions: [
                    FilledButton(
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                        final (key, ptk) = session!;
                        _agreeConsent(key, ptk!, consent.version);
                      },
                      child: const Text('同意并继续'),
                    ),
                  ],
                ),
              );
            });
          }

          return Column(
            children: [
              if (!data.isBound)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _BindBanner(
                    onBind: () => _bind(
                      ref.read(parentSessionProvider.notifier),
                      widget.keyId,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Row(
                  children: [
                    Text(
                      '${data.day}'
                      '${data.isBound ? ' · 已绑定 ${data.boundStudent!.name}' : ' · 未绑定（脱敏视图）'}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              TabBar(controller: _tab, tabs: const [
                Tab(text: '今日'),
                Tab(text: '成绩'),
                Tab(text: '留言'),
              ]),
              Expanded(
                child: TabBarView(
                  controller: _tab,
                  children: [
                    _TodayTab(home: data),
                    const _ExamsTab(),
                    _MessagesTab(
                      isBound: data.isBound,
                      msgCtrl: _msgCtrl,
                      sending: _sending,
                      relation: _relation,
                      onRelation: (r) => setState(() => _relation = r),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TodayTab extends StatelessWidget {
  const _TodayTab({required this.home});

  final ParentHome home;

  @override
  Widget build(BuildContext context) {
    final hasHw = home.homework.any((h) => (h.content ?? '').isNotEmpty);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text('今日作业', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (!hasHw)
          Text(
            '今日无作业',
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          )
        else
          for (final h in home.homework)
            if ((h.content ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h.subject,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(h.content!)),
                  ],
                ),
              ),
        const SizedBox(height: 16),
        Text('今日课程', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (home.timetable.isEmpty)
          Text(
            '今日未排课',
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          )
        else
          for (final p in home.timetable)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text('${p.period}. ${p.subject}${p.teacher == null || p.teacher!.isEmpty ? '' : '（${p.teacher}）'}'),
            ),
        const SizedBox(height: 16),
        Text('今日考勤', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (home.attendanceToday.isEmpty)
          Text(
            home.isBound ? '今天没有异常记录 ✅' : '绑定孩子后可见本人考勤',
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          )
        else
          for (final a in home.attendanceToday)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Text(
                kSlotLabels[a.slot] ?? a.slot,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              title: Text(
                '${a.student} · ${kStatusLabels[a.status] ?? a.status}',
              ),
              subtitle: a.note == null || a.note!.isEmpty ? null : Text(a.note!),
            ),
        const SizedBox(height: 16),
        Text('本周统计', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final w in home.weekly)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(w.student),
            subtitle: Text(
              '请假 ${w.leave} · 迟到 ${w.late} · 旷课 ${w.absent} · 违纪 ${w.violate}',
            ),
          ),
      ],
    );
  }
}

class _ExamsTab extends ConsumerWidget {
  const _ExamsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(parentSessionProvider);
    if (session?.$2 == null) {
      return const Center(child: Text('绑定孩子后可查看历次成绩与 AI 点评'));
    }
    final exams = ref.watch(parentExamsProvider);
    return exams.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('加载失败：$e')),
      data: (list) => list.isEmpty
          ? const Center(child: Text('还没有考试记录'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final exam = list[i];
                return M3ECard(
                  onPressed: () => _showDetail(context, exam),
                  child: ListTile(
                    title: Text(exam.name),
                    subtitle: Text(
                      '${exam.day} · ${exam.scores.length} 科'
                      '${exam.comment == null ? '' : ' · 有 AI 点评'}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _showDetail(BuildContext context, ParentExam exam) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${exam.name}（${exam.day}）'),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final e in exam.scores.entries)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.key),
                  subtitle: Text(
                    '得分 ${e.value.score ?? '缺考'} / ${e.value.full}'
                    '${e.value.avg == null ? '' : ' · 班均 ${e.value.avg!.toStringAsFixed(1)}'}'
                    '${e.value.schoolRank == null ? '' : ' · 校排名 ${e.value.schoolRank}'}',
                  ),
                ),
              if (exam.comment != null) ...[
                const Divider(height: 20),
                Text('AI 点评', style: Theme.of(dialogContext).textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(exam.comment!.text),
              ],
            ],
          ),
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
}

class _MessagesTab extends StatelessWidget {
  const _MessagesTab({
    required this.isBound,
    required this.msgCtrl,
    required this.sending,
    required this.relation,
    required this.onRelation,
  });

  final bool isBound;
  final TextEditingController msgCtrl;
  final bool sending;
  final String relation;
  final void Function(String) onRelation;

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final thread = ref.watch(parentThreadProvider);
        return Column(
          children: [
            Expanded(
              child: thread.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('加载失败：$e')),
                data: (list) => list.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 100),
                          Center(child: Text('暂无留言，给孩子老师写第一条吧')),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final m = list[i];
                          final mine = m.senderType == 'parent';
                          return Align(
                            alignment: mine
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * 0.76,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: mine
                                      ? kParentAmber.withValues(alpha: .14)
                                      : Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(14),
                                    topRight: const Radius.circular(14),
                                    bottomLeft: Radius.circular(mine ? 14 : 4),
                                    bottomRight:
                                        Radius.circular(mine ? 4 : 14),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.senderName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: mine
                                                ? kParentAmber
                                                : Theme.of(context)
                                                    .colorScheme
                                                    .primary,
                                          ),
                                    ),
                                    Text(m.body),
                                    if (m.replyBody != null)
                                      Text(
                                        '↩ ${m.replyName}：${m.replyBody}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: Column(
                  children: [
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final r in kParentRelations)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(r),
                                selected: relation == r,
                                onSelected: (_) => onRelation(r),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: msgCtrl,
                            maxLines: 1,
                            enabled: isBound,
                            decoration: InputDecoration(
                              hintText: isBound ? '给孩子老师留言（≤500 字）' : '先绑定孩子',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}


/// 家长身份辅助色（暖琥珀）：老师看数据用 cyan，家长看孩子用 amber。
const kParentAmber = Color(0xFFB45309);

class _BindBanner extends StatelessWidget {
  const _BindBanner({required this.onBind});

  final VoidCallback onBind;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kParentAmber.withValues(alpha: .08),
        border: Border.all(color: kParentAmber.withValues(alpha: .35)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(
            Icons.auto_awesome_outlined,
            size: 19,
            color: kParentAmber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '绑定孩子后可看本人考勤、成绩与 AI 点评',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: kParentAmber,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onBind,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: kParentAmber,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                '去绑定',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
