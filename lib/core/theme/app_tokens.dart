import 'package:flutter/material.dart';

/// Standard spacing scale for ChillEast UI.
abstract final class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
}

/// Standard corner radius tokens matching [AppTheme].
abstract final class AppRadius {
  static const double sm = 4.0;
  static const double md = 6.0;
  static const double lg = 12.0;
  static const double bubble = 24.0;
  static const double pill = 28.0;

  static const BorderRadius card = BorderRadius.all(Radius.circular(md));
  static const BorderRadius button = BorderRadius.all(Radius.circular(md));
  static const BorderRadius sheet = BorderRadius.vertical(
    top: Radius.circular(md),
  );
}

/// Semantic color tokens exposed via [ThemeExtension] for light and dark themes.
@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  final Color brandPrimary;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color surfaceElevated;
  final Color surfaceSubtle;
  final Color textMuted;
  final Color borderSubtle;

  const AppSemanticColors({
    required this.brandPrimary,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.surfaceElevated,
    required this.surfaceSubtle,
    required this.textMuted,
    required this.borderSubtle,
  });

  static const light = AppSemanticColors(
    brandPrimary: Color(0xFF09C489),
    success: Color(0xFF16A34A),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
    info: Color(0xFF2563EB),
    surfaceElevated: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF5F7F9),
    textMuted: Color(0xFF6B7280),
    borderSubtle: Color(0xFFE5E7EB),
  );

  static const dark = AppSemanticColors(
    brandPrimary: Color(0xFF09C489),
    success: Color(0xFF22C55E),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFEF4444),
    info: Color(0xFF60A5FA),
    surfaceElevated: Color(0xFF1E1E1E),
    surfaceSubtle: Color(0xFF181818),
    textMuted: Color(0xFF9CA3AF),
    borderSubtle: Color(0xFF2E2E2E),
  );

  @override
  AppSemanticColors copyWith({
    Color? brandPrimary,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? surfaceElevated,
    Color? surfaceSubtle,
    Color? textMuted,
    Color? borderSubtle,
  }) {
    return AppSemanticColors(
      brandPrimary: brandPrimary ?? this.brandPrimary,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      textMuted: textMuted ?? this.textMuted,
      borderSubtle: borderSubtle ?? this.borderSubtle,
    );
  }

  @override
  AppSemanticColors lerp(
    covariant ThemeExtension<AppSemanticColors>? other,
    double t,
  ) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      brandPrimary: Color.lerp(brandPrimary, other.brandPrimary, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
    );
  }
}

/// Static non-context palette constants for catalog metadata (e.g. function icons).
abstract final class AppPalette {
  // Function & quick-action group colors (one unified color per section).
  static const Color groupPayment = Color(0xFF1677FF); // Payment Blue
  static const Color groupStudy = Color(0xFFAFB42B); // Lime 700
  static const Color groupLife = Color(0xFF09C489); // Brand Primary
  static const Color groupTravel = Color(0xFF00796B); // Teal 700
  static const Color groupTools = Color(0xFFC2185B); // Pink 700
  static const Color groupMiniApps = Color(0xFFFFA000); // Amber 700

  static const Color jwxt = Color(0xFF009688);
  static const Color emailApply = Color(0xFF5C6BC0);
  static const Color deepseek = Color(0xFFE53935);
  static const Color keychain = Color(0xFF1976D2);
  static const Color neutralSlate = Color(0xFF607D8B);

  /// Material 700 palette matching the timetable's `CourseColorUtils.defaultPaletteOrder`.
  static const List<Color> coursePalette = [
    Color(0xFF303F9F), // Indigo 700
    Color(0xFFE64A19), // Deep Orange 700
    Color(0xFF00796B), // Teal 700
    Color(0xFFC2185B), // Pink 700
    Color(0xFF1976D2), // Blue 700
    Color(0xFFFFA000), // Amber 700
    Color(0xFF7B1FA2), // Purple 700
    Color(0xFF388E3C), // Green 700
    Color(0xFFD32F2F), // Red 700
    Color(0xFF0097A7), // Cyan 700
    Color(0xFFF57C00), // Orange 700
    Color(0xFF512DA8), // Deep Purple 700
    Color(0xFF689F38), // Light Green 700
    Color(0xFF0288D1), // Light Blue 700
    Color(0xFF5D4037), // Brown 700
    Color(0xFFAFB42B), // Lime 700
    Color(0xFF455A64), // Blue Grey 700
    Color(0xFFFBC02D), // Yellow 700
    Color(0xFF616161), // Grey 700
  ];

  /// Canonical ordered list of built-in function IDs used to assign stable
  /// per-function colors across Home quick actions, Functions page, Appearance
  /// reorder screen, and Android/iOS home widgets.
  static const List<String> _orderedFunctionIds = [
    // groupPayment
    'payment_code',
    'scan',
    'recharge',
    'ele_recharge',
    'hot_water',
    // groupStudy
    'library',
    'empty_classroom',
    'score',
    'exam',
    'jwxt',
    'email_apply',
    'borrowing_records',
    'teaching_eval',
    // groupLife
    'repairs',
    'leave',
    'questionnaire',
    'sunshine',
    'dormitory',
    'semester_report',
    'campus_notice',
    'ehall',
    // groupTravel
    'bus',
    'cs_bus',
    'campus_bus_route',
    // groupTools
    'vpn',
    'deepseek',
    // groupMiniApps
    'xgxt',
    'gym',
    'campus_card',
    'keychain',
    'physical_test',
    'info_portal',
    // groupPlugins
    'plugins',
  ];

  /// Stable `id -> Color` lookup table built from [coursePalette].
  static final Map<String, Color> functionColorMap = {
    for (int i = 0; i < _orderedFunctionIds.length; i++)
      _orderedFunctionIds[i]: coursePalette[i % coursePalette.length],
  };

  /// Returns a stable color for [id] (same color on every surface).
  /// Falls back to a deterministic hash into [coursePalette] for plugin entries.
  static Color colorForFunctionId(String id) {
    final mapped = functionColorMap[id];
    if (mapped != null) return mapped;
    var hash = 0;
    for (final codeUnit in id.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7fffffff;
    }
    return coursePalette[hash % coursePalette.length];
  }
}

/// Convenience accessor for [AppSemanticColors] from [BuildContext].
extension AppThemeTokensX on BuildContext {
  AppSemanticColors get appColors {
    final theme = Theme.of(this);
    return theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark
            ? AppSemanticColors.dark
            : AppSemanticColors.light);
  }
}
