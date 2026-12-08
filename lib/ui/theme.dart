import 'package:material_ui/material_ui.dart';

import '../core/data/score.dart';

/// 主题主色（柔和的紫）。
const kAccent = Color(0xFF6C5CE7);
const kAccentCyan = Color(0xFF00B8D9);
const kAccentPink = Color(0xFFF06292);

/// 清透的浅色 / 深色主题。
ThemeData buildAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;

  final background = isDark ? const Color(0xFF0F1117) : const Color(0xFFF5F7FB);
  final surface = isDark ? const Color(0xFF161A24) : Colors.white;
  final surfaceAlt =
      isDark ? const Color(0xFF1C2130) : const Color(0xFFEFF2F9);
  final outline = isDark ? const Color(0xFF262C3A) : const Color(0xFFE4E8F2);
  final onSurface = isDark ? const Color(0xFFE8EAF2) : const Color(0xFF1E2233);

  final scheme = ColorScheme.fromSeed(
    seedColor: kAccent,
    brightness: brightness,
  ).copyWith(
    primary: kAccent,
    secondary: kAccentCyan,
    tertiary: kAccentPink,
    surface: surface,
    onSurface: onSurface,
    outlineVariant: outline,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: outline),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: isDark ? const Color(0xFF12151E) : Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: kAccent.withValues(alpha: isDark ? 0.28 : 0.14),
      height: 66,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: isDark ? const Color(0xFF12151E) : Colors.white,
      indicatorColor: kAccent.withValues(alpha: isDark ? 0.28 : 0.14),
      selectedIconTheme: const IconThemeData(color: kAccent),
      unselectedIconTheme: IconThemeData(
        color: onSurface.withValues(alpha: 0.55),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: surfaceAlt,
      hintStyle: TextStyle(color: onSurface.withValues(alpha: 0.45)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: kAccent.withValues(alpha: 0.65)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surfaceAlt,
      side: BorderSide(color: outline),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: TextStyle(fontSize: 12.5, color: onSurface),
    ),
    dividerTheme: DividerThemeData(color: outline, space: 1, thickness: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        side: BorderSide(color: outline),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}

/// 评级对应的颜色（用于徽章与文字）。
Color statusColor(ScoreStatus status, bool isDark) {
  switch (status) {
    case ScoreStatus.phi:
      return const Color(0xFFE8A93B);
    case ScoreStatus.fc:
      return const Color(0xFF00A3C4);
    case ScoreStatus.v:
      return const Color(0xFF8E7BEF);
    case ScoreStatus.s:
      return const Color(0xFFEA8A45);
    case ScoreStatus.a:
      return const Color(0xFF3FAE72);
    case ScoreStatus.b:
      return const Color(0xFF4E93E8);
    case ScoreStatus.c:
      return const Color(0xFFBFA43A);
    case ScoreStatus.f:
      return isDark ? const Color(0xFF8B8B99) : const Color(0xFF9AA0B0);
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
