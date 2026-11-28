import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:material_ui/material_ui.dart';

/// M3 Expressive 主题令牌。主色沿用 Web 端的 cyan。
const kSeedColor = Color(0xFF0891B2);

M3EThemeData buildLightTheme() => M3EThemeData.light(seedColor: kSeedColor);

M3EThemeData buildDarkTheme() => M3EThemeData.dark(seedColor: kSeedColor);
