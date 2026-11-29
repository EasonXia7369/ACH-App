import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../class/class_providers.dart';
import '../class/models.dart';
import 'board_providers.dart';
import 'quote_providers.dart';

const _kWeekdayFull = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

/// 首页看板 v2：时钟主卡锚点 + 快捷操作条 + 2×2 板块网格。
class BoardPage extends ConsumerStatefulWidget {
  const BoardPage({super.key});

  @override
  ConsumerState<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends ConsumerState<BoardPage> {
  @override
  Widget build(BuildContext context) {
    final cls = ref.watch(currentClassProvider);
    final board = ref.watch(boardDataProvider);

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => _pickClass(context, ref),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(cls?.name ?? '首页'),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
        centerTitle: false,
      ),
      body: board.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) {
          final msg = e is StateError && e.message == 'NO_CLASS'
              ? '暂无可访问的班级'
              : '加载失败：$e';
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(msg, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                M3EButton(
                  onPressed: () => ref.invalidate(boardDataProvider),
                  label: const Text('重试'),
                ),
              ],
            ),
          );
        },
        data: (data) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(boardDataProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              _HeroCard(day: data.day),
              const SizedBox(height: 12),
              _QuickBar(),
              const SizedBox(height: 14),
              _TileGrid(data: data),
              const SizedBox(height: 14),
              _AbnormalList(data: data),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickClass(BuildContext context, WidgetRef ref) async {
    final classes = ref.read(classesProvider).value ?? const <ClassInfo>[];
    final current = ref.read(currentClassProvider);
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Text(
                '选择班级',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            for (final c in classes)
              ListTile(
                leading: Icon(
                  c.id == current?.id
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: c.id == current?.id
                      ? Theme.of(sheetContext).colorScheme.primary
                      : null,
                ),
                title: Text(c.name),
                subtitle: c.grade == null ? null : Text(c.grade!),
                onTap: () {
                  ref.read(currentClassIdProvider.notifier).select(c.id);
                  ref.invalidate(boardDataProvider);
                  Navigator.of(sheetContext).pop();
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// 渐变主卡：实时时钟 + 日期 + 每日寄语。
class _HeroCard extends ConsumerStatefulWidget {
  const _HeroCard({required this.day});

  final String day;

  @override
  ConsumerState<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends ConsumerState<_HeroCard> {
  Timer? _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final quote = ref.watch(dailyQuoteProvider).value;
    final weekday = _kWeekdayFull[DateTime.parse(widget.day).weekday - 1];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.primary.withValues(alpha: .78),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context)
                .colorScheme
                .primary
                .withValues(alpha: .35),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${_two(_now.hour)}:${_two(_now.minute)}',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 42,
                  fontWeight: FontWeight.w700,
                  height: 1,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  _two(_now.second),
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: .8),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${_now.month} 月 ${_now.day} 日 · $weekday',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: .78),
                ),
              ),
            ],
          ),
          if (quote != null && quote.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.format_quote,
                  size: 14,
                  color: Colors.white.withValues(alpha: .8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    quote,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: Colors.white.withValues(alpha: .92),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 快捷操作条：考勤登记 / 请假审批 / 周报月报。
class _QuickBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    Widget icon(IconData d) => Icon(
          d,
          size: 19,
          color: Theme.of(context).colorScheme.primary.withValues(alpha: .85),
        );
    return Row(
      children: [
        _QuickItem(icon: icon(Icons.edit_calendar_outlined), label: '考勤登记', onTap: () => context.push('/attendance')),
        _QuickItem(icon: icon(Icons.event_busy_outlined), label: '请假审批', onTap: () => context.push('/leaves')),
        _QuickItem(icon: icon(Icons.description_outlined), label: '周报月报', onTap: () => context.push('/report')),
      ],
    );
  }
}

class _QuickItem extends StatelessWidget {
  const _QuickItem({required this.icon, required this.label, required this.onTap});

  final Widget icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              icon,
              const SizedBox(height: 5),
              Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

/// 2×2 板块网格：值日 / 课程 / 作业 / 异常。
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.data});

  final BoardData data;

  @override
  Widget build(BuildContext context) {
    final dutyText = data.duty.members.isEmpty
        ? '今日未排值日'
        : data.duty.members.map((m) => m.name).take(2).join('、') +
            (data.duty.members.length > 2 ? ' 等 ${data.duty.members.length} 人' : '');
    final nextPeriod = _nextPeriod(data.timetable);
    final hwSubjects = data.tasks
        .where((t) => (t.content ?? '').isNotEmpty)
        .map((t) => t.subject)
        .toList();
    final abnormalNames = data.attendance
        .take(2)
        .map((r) => '${r.name ?? ''}·${kStatusLabels[r.status] ?? ''}')
        .join(' ');

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _Tile(
                title: '今日值日',
                icon: Icons.groups_outlined,
                big: dutyText,
                sub: data.duty.members.isEmpty
                    ? '点击「考勤登记」查看详情'
                    : '${data.duty.members.length} 人在岗',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(
                title: '今日课程',
                icon: Icons.schedule_outlined,
                big: '${data.timetable.periods.length} 节',
                sub: nextPeriod,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Tile(
                title: '今日作业',
                icon: Icons.edit_note_outlined,
                big: '${hwSubjects.length} 科',
                sub: hwSubjects.isEmpty ? '今日无作业' : hwSubjects.take(3).join(' · '),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(
                title: '考勤异常',
                icon: Icons.warning_amber_outlined,
                big: '${data.attendance.length} 人',
                bigColor: data.attendance.isEmpty
                    ? null
                    : Theme.of(context).colorScheme.error,
                sub: data.attendance.isEmpty ? '全员正常' : abnormalNames,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 近似推算「下一节」：第 1 节 08:00 起，每节 50 分钟（展示用，非真实作息）。
  String _nextPeriod(TimetableToday timetable) {
    if (timetable.periods.isEmpty) return '今日未排课';
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day, 8, 0);
    for (final p in timetable.periods) {
      final begin = start.add(Duration(minutes: (p.period - 1) * 50));
      if (now.isBefore(begin)) {
        return '下一节 · ${p.subject}（第 ${p.period} 节）';
      }
    }
    return '今日课程已结束';
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.title,
    required this.icon,
    required this.big,
    required this.sub,
    this.bigColor,
  });

  final String title;
  final IconData icon;
  final String big;
  final String sub;
  final Color? bigColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .05,
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
              const Spacer(),
              Icon(
                icon,
                size: 16,
                color: Theme.of(context).colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            big,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: bigColor ?? Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}

/// 异常明细（仅在有异常时出现）。
class _AbnormalList extends StatelessWidget {
  const _AbnormalList({required this.data});

  final BoardData data;

  @override
  Widget build(BuildContext context) {
    if (data.attendance.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '异常明细',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
          const SizedBox(height: 6),
          for (final r in data.attendance)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Text(r.name ?? '#${r.studentId}'),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .error
                          .withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${kSlotLabels[r.slot] ?? r.slot}'
                      '${kStatusLabels[r.status] ?? r.status}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  if (r.note != null && r.note!.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r.note!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
