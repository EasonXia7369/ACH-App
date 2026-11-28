import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

import 'core/constants.dart';
import 'core/router.dart';
import 'core/theme.dart';

class ArkApp extends ConsumerWidget {
  const ArkApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final light = buildLightTheme();
    final dark = buildDarkTheme();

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
