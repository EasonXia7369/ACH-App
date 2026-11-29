import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../class/class_providers.dart';
import '../class/models.dart';
import 'homework_repository.dart';
import 'models.dart';

/// 某一天的作业数据（布置内容 + 未交名单）。
class HomeworkDayData {
  const HomeworkDayData({
    required this.day,
    required this.tasks,
    required this.records,
  });

  final String day;
  final List<HomeworkTask> tasks;
  final List<HwRecord> records;

  String? contentOf(String subject) {
    for (final t in tasks) {
      if (t.subject == subject) return t.content ?? '';
    }
    return '';
  }
}

final homeworkDayProvider =
    FutureProvider.autoDispose.family<HomeworkDayData, String>(
  (ref, day) async {
    final cls = ref.watch(currentClassProvider);
    if (cls == null) throw StateError('NO_CLASS');
    final repo = ref.watch(homeworkRepositoryProvider);
    final tasks = await ref
        .watch(classRepositoryProvider)
        .hwTasks(cls.id, day, day);
    final records = await repo.records(cls.id, day, day);
    return HomeworkDayData(day: day, tasks: tasks, records: records);
  },
);
