import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../class/class_providers.dart';
import 'ai_models.dart';

class AiRepository {
  AiRepository(this._dio);

  final Dio _dio;

  Future<bool> enabled() async {
    final r = await _dio.get('/api/ai/status');
    return asMap(r.data)['enabled'] == true;
  }

  Future<ExamSummaryData?> examSummary(int classId, int examId) async {
    final r = await _dio.get('/api/classes/$classId/exams/$examId/summary');
    final data = asMap(r.data);
    final summary = data['summary'];
    if (summary == null) return null;
    return ExamSummaryData.fromJson(Map<String, dynamic>.from(summary));
  }

  Future<ExamSummaryData> generateExamSummary(
    int classId,
    int examId, {
    bool force = false,
  }) async {
    final r = await _dio.post(
      '/api/classes/$classId/exams/$examId/summary',
      data: {'force': force},
    );
    return ExamSummaryData.fromJson(asMap(r.data));
  }

  Future<List<ExamComment>> comments(int classId, int examId) async {
    final r = await _dio.get('/api/classes/$classId/exams/$examId/comments');
    return (asMap(r.data)['comments'] as List<dynamic>? ?? const [])
        .map((e) => ExamComment.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// AI 生成单人点评（面向家长，用真名）。
  Future<ExamComment> generateComment(
    int classId,
    int examId, {
    required int studentId,
    String? extraNote,
    bool force = false,
  }) async {
    final r = await _dio.post(
      '/api/classes/$classId/exams/$examId/comments',
      data: {
        'student_id': studentId,
        if (extraNote != null && extraNote.isNotEmpty) 'extra_note': extraNote,
        'force': force,
      },
    );
    return ExamComment.fromJson(
      asMap(r.data)['comment'] as Map<String, dynamic>,
    );
  }

  /// 手动修改点评（≤600 字，fp 置空防覆盖）。
  Future<void> updateComment(
    int classId,
    int examId, {
    required int studentId,
    required String text,
  }) async {
    await _dio.put(
      '/api/classes/$classId/exams/$examId/comments/$studentId',
      data: {'text': text},
    );
  }

  Future<ImportParseResult> importParse(
    int classId,
    int examId,
    String text,
  ) async {
    final r = await _dio.post(
      '/api/classes/$classId/exams/$examId/import-parse',
      data: {'text': text},
    );
    return ImportParseResult.fromJson(asMap(r.data));
  }

  Future<ExamTrends> trends(int classId) async {
    final r = await _dio.get('/api/classes/$classId/exams/trends');
    return ExamTrends.fromJson(asMap(r.data));
  }
}

final aiRepositoryProvider =
    Provider<AiRepository>((ref) => AiRepository(ref.watch(dioProvider)));

final aiStatusProvider = FutureProvider.autoDispose<bool>((ref) {
  return ref.watch(aiRepositoryProvider).enabled();
});

final examAiSummaryProvider =
    FutureProvider.autoDispose.family<ExamSummaryData?, int>((ref, examId) {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(aiRepositoryProvider).examSummary(cls.id, examId);
});

final examCommentsProvider =
    FutureProvider.autoDispose.family<List<ExamComment>, int>((ref, examId) {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(aiRepositoryProvider).comments(cls.id, examId);
});

final examTrendsProvider = FutureProvider.autoDispose<ExamTrends>((ref) {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(aiRepositoryProvider).trends(cls.id);
});
