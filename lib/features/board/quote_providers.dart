import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../class/class_providers.dart';
import '../settings/models.dart' show QuoteConfig;
import '../settings/settings_repository.dart';

/// 内置寄语池（与 Web 端 BoardView QUOTES 同源语义）。
const kBuiltInQuotes = [
  '学习如逆水行舟，不进则退。',
  '今日事，今日毕。',
  '千里之行，始于足下。',
  '勿以恶小而为之，勿以善小而不为。',
  '书山有路勤为径，学海无涯苦作舟。',
  '路漫漫其修远兮，吾将上下而求索。',
  '业精于勤，荒于嬉；行成于思，毁于随。',
  '只要功夫深，铁杵磨成针。',
  '宝剑锋从磨砺出，梅花香自苦寒来。',
  '少壮不努力，老大徒伤悲。',
  '黑发不知勤学早，白首方悔读书迟。',
  '不积跬步，无以至千里。',
  '三人行，必有我师焉。',
  '温故而知新，可以为师矣。',
  '学而不思则罔，思而不学则殆。',
  '知之者不如好之者，好之者不如乐之者。',
  '博学之，审问之，慎思之，明辨之，笃行之。',
  '玉不琢，不成器；人不学，不知义。',
  '长风破浪会有时，直挂云帆济沧海。',
  '天生我材必有用。',
  '会当凌绝顶，一览众山小。',
  '纸上得来终觉浅，绝知此事要躬行。',
  '问渠那得清如许，为有源头活水来。',
  '读书破万卷，下笔如有神。',
  '敏而好学，不耻下问。',
  '近朱者赤，近墨者黑。',
  '千里之堤，毁于蚁穴。',
  '己所不欲，勿施于人。',
];

/// 当日寄语：按 quote-config 来源取值，按日期稳定（同一天同一条）。
final dailyQuoteProvider = FutureProvider.autoDispose<String>((ref) async {
  final cls = ref.watch(currentClassProvider);
  if (cls == null) throw StateError('NO_CLASS');
  final QuoteConfig config;
  try {
    config = await ref.watch(settingsRepositoryProvider).quoteConfig(cls.id);
  } catch (_) {
    return _pickBuiltin();
  }
  if (config.source == 'hitokoto') {
    try {
      final cats = config.cats.isEmpty ? '' : '&c=${config.cats.join('&c=')}';
      final r = await Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 8),
        ),
      ).get('https://v1.hitokoto.cn/?max_length=${config.maxLength}$cats');
      final data = r.data;
      if (data is Map && data['hitokoto'] is String) {
        return data['hitokoto'] as String;
      }
    } catch (_) {
      return _pickBuiltin();
    }
  }
  return _pickBuiltin();
});

String _pickBuiltin() {
  // 以当日日期为种子：同一天全班看到同一条。
  final now = DateTime.now();
  final seed = now.year * 10000 + now.month * 100 + now.day;
  return kBuiltInQuotes[seed % kBuiltInQuotes.length];
}
