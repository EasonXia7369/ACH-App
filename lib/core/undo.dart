import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 可撤销操作条目（与 Web 端 useUndo 同语义）：
/// 不做整页快照，每个操作自己提供「把旧值写回」的回调，走原接口最安全。
class UndoEntry {
  const UndoEntry({
    required this.label,
    required this.undo,
    this.kind = 'other',
    DateTime? at,
  }) : at = at ?? DateTime.now();

  final String label;

  /// attendance / homework / exam / duty / leave / other
  final String kind;
  final Future<void> Function() undo;
  final DateTime at;

  String get kindLabel => switch (kind) {
        'attendance' => '考勤',
        'homework' => '作业',
        'exam' => '考试',
        'duty' => '值日',
        'leave' => '请假',
        _ => '其他',
      };
}

/// 撤销栈：只有栈顶可一键撤销；历史面板可选一条往前回退（连带撤销中间步骤）。
/// 最多 30 步，闲置 30 分钟整栈作废（拖太久写回旧值风险更大）。
class UndoManager extends Notifier<List<UndoEntry>> {
  static const _maxSteps = 30;
  static const _ttl = Duration(minutes: 30);

  Timer? _ttlTimer;

  @override
  List<UndoEntry> build() {
    ref.onDispose(() => _ttlTimer?.cancel());
    return [];
  }

  void push(String label, Future<void> Function() undo, {String kind = 'other'}) {
    _armTtl();
    state = [...state, UndoEntry(label: label, undo: undo, kind: kind)]
        .take(_maxSteps)
        .toList();
  }

  /// 撤销栈顶一条。
  Future<void> undoTop() async {
    if (state.isEmpty) return;
    await _undoTo(state.length - 1);
  }

  /// 撤销到第 [index] 条（含）：从栈顶往回逐条执行 undo。
  Future<void> _undoTo(int index) async {
    if (index < 0 || index >= state.length) return;
    final targets = state.sublist(index).reversed.toList();
    state = state.sublist(0, index);
    for (final entry in targets) {
      try {
        await entry.undo();
      } catch (_) {
        // 单条撤销失败不阻断其余回退（数据以服务端校验为准）。
      }
    }
  }

  /// 历史面板入口：撤销到某条。
  Future<void> undoToEntry(UndoEntry entry) async {
    final index = state.indexWhere((e) => identical(e, entry) || e.at == entry.at && e.label == entry.label);
    if (index >= 0) await _undoTo(index);
  }

  void clear() {
    _ttlTimer?.cancel();
    state = [];
  }

  void _armTtl() {
    _ttlTimer?.cancel();
    _ttlTimer = Timer(_ttl, () {
      state = [];
    });
  }
}

final undoManagerProvider =
    NotifierProvider<UndoManager, List<UndoEntry>>(UndoManager.new);
