import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/api_client.dart';
import '../../core/api/json.dart';
import '../../core/undo.dart';
import '../class/class_providers.dart';
import 'models.dart';

class TimetableRepository {
  TimetableRepository(this._dio);

  final Dio _dio;

  Future<List<TimetableRow>> all(int classId) async {
    final r = await _dio.get('/api/classes/$classId/timetable');
    return (asMap(r.data)['timetable'] as List<dynamic>? ?? const [])
        .map((e) => TimetableRow.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// 覆盖某天课表（subject 空白的会被服务端丢弃）。
  Future<void> saveDay(
    int classId, {
    required int weekday,
    required List<TimetableRow> periods,
  }) async {
    await _dio.put(
      '/api/classes/$classId/timetable',
      data: {
        'weekday': weekday,
        'periods': [
          for (final p in periods)
            {
              'period': p.period,
              'subject': p.subject,
              'teacher': p.teacher,
            },
        ],
      },
    );
  }

  Future<void> importCses(
    int classId,
    Map<int, List<TimetableRow>> days,
  ) async {
    for (final entry in days.entries) {
      await saveDay(
        classId,
        weekday: entry.key,
        periods: List<TimetableRow>.from(entry.value),
      );
    }
  }

  Future<void> exportShare(int classId, String className) async {
    final rows = await all(classId);
    final yaml = exportCses(rows);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/课表_$className.yaml');
    await file.writeAsString(yaml);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: 'text/yaml')]),
    );
  }
}

final timetableRepositoryProvider = Provider<TimetableRepository>(
  (ref) => TimetableRepository(ref.watch(dioProvider)),
);

/// 整周课表。
final timetableProvider =
    FutureProvider.autoDispose<List<TimetableRow>>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  return ref.watch(timetableRepositoryProvider).all(cls.id);
});

/// 记录课表撤销（整周覆盖回写）。
void pushTimetableUndo(
  WidgetRef ref,
  int classId,
  List<TimetableRow> oldRows,
  String label,
) {
  ref.read(undoManagerProvider.notifier).push(
    label,
    () async {
      // 旧课表按天回写。
      final byDay = <int, List<TimetableRow>>{};
      for (final r in oldRows) {
        byDay.putIfAbsent(r.weekday, () => []).add(r);
      }
      for (final entry in byDay.entries) {
        await ref
            .read(timetableRepositoryProvider)
            .saveDay(classId, weekday: entry.key, periods: entry.value);
      }
      ref.invalidate(timetableProvider);
    },
    kind: 'other',
  );
}
