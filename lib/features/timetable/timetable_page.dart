import 'dart:io';

import 'package:file_picker/file_picker.dart' as fp;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/undo.dart';
import '../board/board_providers.dart';
import '../class/class_providers.dart';
import 'models.dart';
import 'timetable_repository.dart';

/// 课程表：按天编辑 1~12 节 + CSES 导入导出。
class TimetablePage extends ConsumerStatefulWidget {
  const TimetablePage({super.key});

  @override
  ConsumerState<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends ConsumerState<TimetablePage> {
  int _weekday = 1;
  final _controllers = <int, (TextEditingController, TextEditingController)>{};
  bool _busy = false;
  String _note = '';

  @override
  void dispose() {
    for (final pair in _controllers.values) {
      pair.$1.dispose();
      pair.$2.dispose();
    }
    super.dispose();
  }

  (TextEditingController, TextEditingController) _ctrlFor(
    List<TimetableRow> rows,
    int period,
  ) {
    return _controllers.putIfAbsent(period, () {
      final existing = rows.where((r) => r.period == period).firstOrNull;
      return (
        TextEditingController(text: existing?.subject ?? ''),
        TextEditingController(text: existing?.teacher ?? ''),
      );
    });
  }

  void _syncControllers(List<TimetableRow> dayRows) {
    // 清掉已不存在的 period 控制器
    for (final period in _controllers.keys.toList()) {
      final stillThere = dayRows.any((r) => r.period == period);
      if (!stillThere &&
          _controllers[period]!.$1.text.isEmpty &&
          _controllers[period]!.$2.text.isEmpty) {
        final pair = _controllers.remove(period)!;
        pair.$1.dispose();
        pair.$2.dispose();
      }
    }
  }

  Future<void> _saveDay(int? classId) async {
    if (classId == null) return;
    final oldRows = ref.read(timetableProvider).value ?? const <TimetableRow>[];
    final periods = <TimetableRow>[];
    for (final entry in _controllers.entries) {
      final subject = entry.value.$1.text.trim();
      if (subject.isEmpty) continue;
      periods.add(
        TimetableRow(
          weekday: _weekday,
          period: entry.key,
          subject: subject,
          teacher: entry.value.$2.text.trim(),
        ),
      );
    }
    setState(() => _busy = true);
    try {
      await ref.read(timetableRepositoryProvider).saveDay(
            classId,
            weekday: _weekday,
            periods: periods,
          );
      ref.read(undoManagerProvider.notifier).push(
        '${kWeekdayNamesCn[_weekday - 1]} 课表（${periods.length} 节）',
        () async {
          final oldDay = oldRows.where((r) => r.weekday == _weekday).toList();
          await ref.read(timetableRepositoryProvider).saveDay(
                classId,
                weekday: _weekday,
                periods: oldDay,
              );
          ref.invalidate(timetableProvider);
        },
        kind: 'other',
      );
      ref.invalidate(timetableProvider);
      ref.invalidate(boardDataProvider);
      if (mounted) {
        setState(() => _note = '${kWeekdayNamesCn[_weekday - 1]} 课表已保存（${periods.length} 节）');
      }
    } catch (err) {
      if (mounted) {
        setState(() => _note = '保存失败：${serverError(err)}');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importCses(int? classId) async {
    if (classId == null) return;
    // file_picker 13：直接返回 List<PlatformFile>（取消时为空）。
    final picked = await fp.FilePicker.pickFiles(
      type: fp.FileType.custom,
      allowedExtensions: const ['yml', 'yaml'],
    );
    if (picked.isEmpty) return;
    final file = picked.single;
    if (file.path == null) return;
    setState(() => _busy = true);
    try {
      final text = await File(file.path!).readAsString();
      final parsed = parseCses(text);
      final oldRows = ref.read(timetableProvider).value ?? const <TimetableRow>[];
      await ref.read(timetableRepositoryProvider).importCses(
            classId,
            parsed.days,
          );
      ref.read(undoManagerProvider.notifier).push(
        'CSES 导入（${parsed.days.length} 天）',
        () async {
          final byDay = <int, List<TimetableRow>>{};
          for (final r in oldRows) {
            byDay.putIfAbsent(r.weekday, () => []).add(r);
          }
          await ref
              .read(timetableRepositoryProvider)
              .importCses(classId, byDay);
          ref.invalidate(timetableProvider);
        },
        kind: 'other',
      );
      ref.invalidate(timetableProvider);
      ref.invalidate(boardDataProvider);
      if (mounted) {
        var note = '已导入 ${parsed.days.length} 天 / '
            '${parsed.days.values.fold<int>(0, (n, list) => n + list.length)} 节课程';
        if (parsed.skipped.isNotEmpty) {
          note += '；跳过单双周：${parsed.skipped.join('、')}';
        }
        setState(() => _note = note);
      }
    } catch (err) {
      if (mounted) {
        setState(() => _note = '导入失败：$err');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportCses(int? classId) async {
    if (classId == null) return;
    setState(() => _busy = true);
    try {
      final cls = ref.read(currentClassProvider);
      await ref
          .read(timetableRepositoryProvider)
          .exportShare(classId, cls?.name ?? 'class');
      if (mounted) {
        setState(() => _note = '已导出 CSES YAML（第 1 节按 08:00、每节 40 分钟推算）');
      }
    } catch (err) {
      if (mounted) {
        setState(() => _note = '导出失败：$err');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cls = ref.watch(currentClassProvider);
    final timetable = ref.watch(timetableProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('课程表'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: '导入 CSES',
            onPressed: _busy ? null : () => _importCses(cls?.id),
          ),
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: '导出 CSES',
            onPressed: _busy ? null : () => _exportCses(cls?.id),
          ),
        ],
      ),
      body: timetable.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('加载失败：$e')),
        data: (rows) {
          final dayRows = rows.where((r) => r.weekday == _weekday).toList()
            ..sort((a, b) => a.period - b.period);
          _syncControllers(dayRows);
          final maxUsed = [
            kMaxPeriod,
            if (dayRows.isNotEmpty) dayRows.last.period,
          ].reduce((a, b) => a > b ? a : b);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              M3ESegmentedButton<int>(
                segments: [
                  for (var i = 1; i <= 7; i++)
                    M3ESegment(value: i, label: kWeekdayNamesCn[i - 1]),
                ],
                selected: {_weekday},
                onSelectionChanged: (sel) {
                  if (sel.isNotEmpty) setState(() => _weekday = sel.first);
                },
              ),
              const SizedBox(height: 12),
              if (_note.isNotEmpty) ...[
                Text(
                  _note,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
              ],
              for (var period = 1; period <= maxUsed + 1 && period <= kMaxPeriod; period++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 44,
                        child: Text(
                          '$period',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Expanded(
                        child: M3ETextField(
                          controller: _ctrlFor(dayRows, period).$1,
                          label: '科目',
                          placeholder: period > dayRows.length ? '留空删除' : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 110,
                        child: M3ETextField(
                          controller: _ctrlFor(dayRows, period).$2,
                          label: '教师',
                        ),
                      ),
                    ],
                  ),
                ),
              FilledButton.icon(
                onPressed: _busy ? null : () => _saveDay(cls?.id),
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: const Text('保存当天课表（全量覆盖）'),
              ),
              const SizedBox(height: 8),
              Text(
                '支持 CSES v1 通用课表（.yml/.yaml，兼容 ClassIsland 等）。'
                '导入覆盖对应星期；单/双周课表将被跳过。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}
