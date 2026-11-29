import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/utils/dates.dart';
import '../class/class_providers.dart';
import 'duty_repository.dart';

DateTime mondayOf(DateTime d) => d.subtract(Duration(days: d.weekday - 1));

String weekStartOf(DateTime d) => formatDate(mondayOf(d));

/// 选中周的周一。App 生命周期内保留，切班不改。
class SelectedWeek extends Notifier<DateTime> {
  @override
  DateTime build() => mondayOf(DateTime.now());

  void shift(int weeks) => state = state.add(Duration(days: 7 * weeks));

  void backToCurrent() => state = mondayOf(DateTime.now());
}

final selectedWeekProvider =
    NotifierProvider<SelectedWeek, DateTime>(SelectedWeek.new);

final dutyWeekProvider =
    FutureProvider.autoDispose<DutyWeek>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  final week = ref.watch(selectedWeekProvider);
  return ref.watch(dutyRepositoryProvider).week(cls.id, weekStartOf(week));
});
