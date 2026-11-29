import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../class/class_providers.dart';
import 'exams_repository.dart';
import 'models.dart';

final examsProvider = FutureProvider.autoDispose<List<Exam>>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(examsRepositoryProvider).list(cls.id);
});

final examDetailProvider =
    FutureProvider.autoDispose.family<ExamDetail, int>((ref, examId) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(examsRepositoryProvider).detail(cls.id, examId);
});
