import 'package:material_ui/material_ui.dart';

import '../core/data/score.dart';

/// 主题主色（Phigros 风格的霓虹紫）。
const kAccent = Color(0xFF8A5CFF);
const kAccentCyan = Color(0xFF22E0FF);
const kAccentPink = Color(0xFFFF4D8D);

ThemeData buildAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: kAccent,
    brightness: brightness,
  ).copyWith(
    secondary: kAccentCyan,
    tertiary: kAccentPink,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor:
        isDark ? const Color(0xFF0B0B11) : const Color(0xFFF6F4FB),
    appBarTheme: AppBarTheme(
      backgroundColor: isDark ? const Color(0xFF12121A) : null,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: isDark ? const Color(0xFF15151F) : Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDark ? const Color(0xFF23232F) : const Color(0xFFE4E0EC),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: isDark ? const Color(0xFF101017) : null,
      indicatorColor: kAccent.withValues(alpha: 0.22),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: isDark ? const Color(0xFF101017) : null,
      indicatorColor: kAccent.withValues(alpha: 0.22),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      filled: true,
      fillColor: isDark ? const Color(0xFF1B1B26) : const Color(0xFFEDEAF4),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    dividerTheme: DividerThemeData(
      color: isDark ? const Color(0xFF23232F) : const Color(0xFFE4E0EC),
      space: 1,
    ),
  );
}

/// 评级对应的颜色（用于徽章与文字）。
Color statusColor(ScoreStatus status, bool isDark) {
  switch (status) {
    case ScoreStatus.phi:
      return const Color(0xFFFFC145);
    case ScoreStatus.fc:
      return kAccentCyan;
    case ScoreStatus.v:
      return const Color(0xFFB388FF);
    case ScoreStatus.s:
      return const Color(0xFFFF9F45);
    case ScoreStatus.a:
      return const Color(0xFF66D98A);
    case ScoreStatus.b:
      return const Color(0xFF5AA7FF);
    case ScoreStatus.c:
      return const Color(0xFFD9C55A);
    case ScoreStatus.f:
      return isDark ? const Color(0xFF8B8B99) : const Color(0xFF777777);
  }
}

/// 难度对应的颜色。
Color difficultyColor(String label) {
  switch (label) {
    case 'EZ':
      return const Color(0xFF4CC38A);
    case 'HD':
      return const Color(0xFF4AA8FF);
    case 'IN':
      return const Color(0xFFE05C8A);
    case 'AT':
      return const Color(0xFFB388FF);
    default:
      return const Color(0xFF888888);
  }
}
