import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'features/class/class_providers.dart';
import 'features/messages/messages_repository.dart';

class ArkApp extends ConsumerWidget {
  const ArkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final light = buildLightTheme();
    final dark = buildDarkTheme();

    // WS 实时通道随当前班级接线（有班连、无班断）。
    ref.listen(currentClassProvider, (prev, next) {
      final realtime = ref.read(realtimeServiceProvider);
      if (next != null) {
        realtime.connect(next.id);
      } else {
        realtime.disconnect();
      }
    });

    return MaterialApp.router(
      title: kAppTitle,
      routerConfig: ref.watch(routerProvider),
      theme: light.toThemeData(),
      darkTheme: dark.toThemeData(),
      themeMode: ThemeMode.system,
      debugShowCheckedModeBanner: false,
      builder: (context, child) => M3ETheme(
        data: MediaQuery.platformBrightnessOf(context) == Brightness.dark
            ? dark
            : light,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
