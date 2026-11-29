import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import '../../core/undo.dart';
import '../../core/utils/dates.dart';
import '../board/board_providers.dart';
import '../class/class_providers.dart';
import '../class/models.dart';
import 'attendance_repository.dart';
import 'models.dart';

/// 考勤登记页：单日三时段矩阵（异常格），保存即提交。
class AttendancePage extends ConsumerStatefulWidget {
  const AttendancePage({super.key});

  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  DateTime _day = DateTime.now();
  String _slot = 'morning';

  /// 本地编辑：(studentId, slot) → (status, note)（present=出勤/清除）。
  final _edits = <String, (String, String?)>{};
  bool _busy = false;

  String get _dayStr => formatDate(_day);
  String _key(int studentId, String slot) => '$studentId/$slot';

  @override
  Widget build(BuildContext context) {
    final cls = ref.watch(currentClassProvider);
    final detail = ref.watch(classDetailProvider);
    final records = ref.watch(attendanceDayProvider(_dayStr));

    return Scaffold(
      appBar: AppBar(
        title: const Text('考勤登记'),
        actions: [
          IconButton(
            icon: const Icon(Icons.query_stats),
            tooltip: '月度统计',
            onPressed: () => context.push('/attendance/stats'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: (_busy || _edits.isEmpty) ? null : () => _save(cls?.id),
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save),
        label: Text(_busy ? '保存中…' : '保存 ${_edits.length} 处修改'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(() {
                    _day = _day.subtract(const Duration(days: 1));
                    _edits.clear();
                  }),
                ),
                Expanded(
                  child: InkWell(
                    onTap: _pickDay,
                    child: Center(
                      child: Text(
                        '$_dayStr · ${kWeekdayNames[DateTime.parse(_dayStr).weekday - 1]}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(() {
                    _day = _day.add(const Duration(days: 1));
                    _edits.clear();
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // 时段切换
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: M3ESegmentedButton<String>(
              segments: [
                for (final s in kSlotLabels.entries)
                  M3ESegment(value: s.key, label: '${s.value}时段'),
              ],
              selected: {_slot},
              onSelectionChanged: (sel) {
                if (sel.isNotEmpty) setState(() => _slot = sel.first);
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: detail.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('加载失败：$e')),
              data: (d) {
                final students = [...d.students]..sort((a, b) => a.seq - b.seq);
                return records.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('加载失败：$e')),
                  data: (recs) {
                    final byStudentSlot = <String, AttendanceRecord>{
                      for (final r in recs) '${r.studentId}/${r.slot}': r,
                    };
                    return RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(attendanceDayProvider(_dayStr)),
                      child: ListView(
                        padding:
                            const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        children: [
                          for (final s in students.where((s) => s.active))
                            _StudentRow(
                              student: s,
                              slot: _slot,
                              record: byStudentSlot['${s.id}/$_slot'],
                              edit: _edits[_key(s.id, _slot)]?.$1,
                              onTap: () => _pickStatus(s, byStudentSlot),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() {
        _day = picked;
        _edits.clear();
      });
    }
  }

  Future<void> _pickStatus(
    StudentBrief s,
    Map<String, AttendanceRecord> byStudentSlot,
  ) async {
    final existing = _edits[_key(s.id, _slot)];
    final current =
        existing?.$1 ?? byStudentSlot['${s.id}/$_slot']?.status ?? 'present';
    final noteCtrl = TextEditingController(text: existing?.$2 ?? '');

    final picked = await showModalBottomSheet<(String, String?)>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  '${s.name} · ${kSlotLabels[_slot]}时段',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              for (final status in kAttendanceStatuses)
                ListTile(
                  leading: Icon(
                    current == status
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: current == status
                        ? Theme.of(sheetContext).colorScheme.primary
                        : null,
                  ),
                  title: Text(kStatusLabels[status] ?? status),
                  subtitle: status == 'present'
                      ? const Text('出勤不记录（清除异常标记）')
                      : null,
                  onTap: () => Navigator.of(sheetContext).pop(
                    (status, noteCtrl.text.trim()),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: '备注（可选）',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      if (picked.$1 == current && (picked.$2 ?? '').isEmpty) return;
      _edits[_key(s.id, _slot)] = picked;
    });
  }

  Future<void> _save(int? classId) async {
    if (classId == null || _edits.isEmpty) return;
    setState(() => _busy = true);
    try {
      // 撤销快照：改动格的旧状态（写回时 present=清除异常）。
      final oldRecords =
          ref.read(attendanceDayProvider(_dayStr)).value ?? const [];
      final oldByKey = <String, String>{
        for (final r in oldRecords) '${r.studentId}/${r.slot}': r.status,
      };
      final oldNotes = <String, String?>{
        for (final r in oldRecords) '${r.studentId}/${r.slot}': r.note,
      };
      final snapshot = <String, (String, String?)>{
        for (final key in _edits.keys)
          key: (oldByKey[key] ?? 'present', oldNotes[key]),
      };

      await ref.read(attendanceRepositoryProvider).save(
            classId,
            _dayStr,
            [
              for (final e in _edits.entries)
                AttendanceEntry(
                  studentId: int.parse(e.key.split('/')[0]),
                  slot: e.key.split('/')[1],
                  status: e.value.$1,
                  note: e.value.$2,
                ),
            ],
          );
      ref.read(undoManagerProvider.notifier).push(
            '$_dayStr · ${_edits.length} 处状态修改',
            () async {
              await ref.read(attendanceRepositoryProvider).save(
                    classId,
                    _dayStr,
                    [
                      for (final e in snapshot.entries)
                        AttendanceEntry(
                          studentId: int.parse(e.key.split('/')[0]),
                          slot: e.key.split('/')[1],
                          status: e.value.$1,
                          note: e.value.$2,
                        ),
                    ],
                  );
              ref.invalidate(attendanceDayProvider(_dayStr));
              ref.invalidate(boardDataProvider);
            },
            kind: 'attendance',
          );
      ref.invalidate(attendanceDayProvider(_dayStr));
      ref.invalidate(boardDataProvider);
      if (mounted) {
        setState(() => _edits.clear());
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('考勤已保存')));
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
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({
    required this.student,
    required this.slot,
    required this.record,
    required this.edit,
    required this.onTap,
  });

  final StudentBrief student;
  final String slot;
  final AttendanceRecord? record;
  final String? edit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = edit ?? record?.status ?? 'present';
    final edited = edit != null && edit != record?.status;
    final color = switch (status) {
      'present' => Colors.green.shade600,
      'leave' => Colors.blue.shade500,
      'late' => Colors.orange.shade600,
      'absent' => Colors.red.shade600,
      'violate' => Colors.purple.shade500,
      _ => Theme.of(context).colorScheme.outline,
    };
    final label = kStatusLabels[status] ?? '出勤';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Text(
        '${student.seq}',
        style: Theme.of(context).textTheme.labelLarge,
      ),
      title: Text(
        student.name,
        style: edited
            ? TextStyle(color: Theme.of(context).colorScheme.primary)
            : null,
      ),
      subtitle: edited ? const Text('待保存') : null,
      trailing: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
