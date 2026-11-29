import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import 'models.dart';

class ExamsRepository {
  ExamsRepository(this._dio);

  final Dio _dio;

  Future<List<Exam>> list(int classId) async {
    final r = await _dio.get('/api/classes/$classId/exams');
    return (asMap(r.data)['exams'] as List<dynamic>? ?? const [])
        .map((e) => Exam.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<ExamDetail> detail(int classId, int examId) async {
    final r = await _dio.get('/api/classes/$classId/exams/$examId');
    return ExamDetail.fromJson(asMap(r.data));
  }

  /// 建考试。同名同日服务端防重（400）。
  Future<Exam> create(
    int classId, {
    required String name,
    required String day,
    required List<ExamSubject> subjects,
  }) async {
    final r = await _dio.post(
      '/api/classes/$classId/exams',
      data: {
        'name': name,
        'day': day,
        'subjects': subjects.map((s) => s.toJson()).toList(),
      },
    );
    return Exam.fromJson(asMap(r.data)['exam'] as Map<String, dynamic>);
  }

  /// 改名/改日期。
  Future<void> update(
    int classId,
    int examId, {
    String? name,
    String? day,
  }) async {
    await _dio.put(
      '/api/classes/$classId/exams/$examId',
      data: {'name': ?name, 'day': ?day},
    );
  }

  Future<void> delete(int classId, int examId) =>
      _dio.delete('/api/classes/$classId/exams/$examId');

  /// 录分是全量替换：提交前必须攒齐整张矩阵（分数 + 可选班名/校名排名）。
  Future<void> saveScores(
    int classId,
    int examId,
    List<ScoreRow> rows,
  ) async {
    await _dio.put(
      '/api/classes/$classId/exams/$examId/scores',
      data: {
        'scores': [
          for (final row in rows)
            for (final e in row.scores.entries)
              {
                'student_id': row.studentId,
                'subject': e.key,
                'score': e.value,
                'class_rank': ?row.classRanks[e.key],
                'school_rank': ?row.schoolRanks[e.key],
              },
        ],
      },
    );
  }
}

final examsRepositoryProvider = Provider<ExamsRepository>(
  (ref) => ExamsRepository(ref.watch(dioProvider)),
);
