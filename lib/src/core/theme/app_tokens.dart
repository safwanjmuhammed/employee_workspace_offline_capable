import 'package:flutter/material.dart';

/// Spacing scale tokens used consistently across the ShiftSync UI.
abstract final class AppSpacing {
  /// 4 dp — micro gap (e.g. icon-to-label inside a chip).
  static const double xs = 4;

  /// 8 dp — compact gap between related elements.
  static const double sm = 8;

  /// 12 dp — default vertical gap between cards or form groups.
  static const double md = 12;

  /// 16 dp — standard screen padding and card content inset.
  static const double lg = 16;

  /// 24 dp — generous section separation.
  static const double xl = 24;
}

/// Border radius tokens for cards, chips, and interactive controls.
abstract final class AppRadius {
  /// 8 dp — subtle inner containers and banners.
  static const double sm = 8;

  /// 14 dp — standard card corners.
  static const double md = 14;

  /// 999 dp — full pill radius for status badges.
  static const double pill = 999;
}

/// Semantic color tokens exposed via [ThemeExtension] so widgets remain
/// decoupled from concrete light/dark color palettes.
@immutable
class AppColorTokens extends ThemeExtension<AppColorTokens> {
  /// Creates a complete set of semantic UI colors.
  const AppColorTokens({
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.success,
    required this.successSurface,
    required this.warning,
    required this.warningSurface,
    required this.danger,
    required this.dangerSurface,
    required this.neutral,
    required this.neutralSurface,
  });

  /// Primary elevated card surface color.
  final Color surface;

  /// Subtle background surface (scaffold canvas / secondary container).
  final Color surfaceSubtle;

  /// Hairline divider and card outline color.
  final Color border;

  /// Primary high-contrast foreground text color.
  final Color textPrimary;

  /// Muted secondary metadata text color.
  final Color textSecondary;

  /// Brand accent color for primary calls-to-action.
  final Color accent;

  /// Foreground color for synced / online / active states.
  final Color success;

  /// Tinted surface behind [success] indicators.
  final Color successSurface;

  /// Foreground color for pending-sync / offline states.
  final Color warning;

  /// Tinted surface behind [warning] indicators.
  final Color warningSurface;

  /// Foreground color for rejected / error states.
  final Color danger;

  /// Tinted surface behind [danger] indicators.
  final Color dangerSurface;

  /// Foreground color for inactive / neutral badges.
  final Color neutral;

  /// Tinted surface behind [neutral] indicators.
  final Color neutralSurface;

  /// Light mode semantic color palette.
  static const AppColorTokens light = AppColorTokens(
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF6F7F9),
    border: Color(0xFFE4E7EC),
    textPrimary: Color(0xFF101828),
    textSecondary: Color(0xFF667085),
    accent: Color(0xFF2563EB),
    success: Color(0xFF15803D),
    successSurface: Color(0xFFECFDF3),
    warning: Color(0xFFB45309),
    warningSurface: Color(0xFFFEF3C7),
    danger: Color(0xFFB91C1C),
    dangerSurface: Color(0xFFFEE2E2),
    neutral: Color(0xFF475467),
    neutralSurface: Color(0xFFF2F4F7),
  );

  /// Dark mode semantic color palette.
  static const AppColorTokens dark = AppColorTokens(
    surface: Color(0xFF151922),
    surfaceSubtle: Color(0xFF0D1017),
    border: Color(0xFF262D3D),
    textPrimary: Color(0xFFF2F4F7),
    textSecondary: Color(0xFF98A2B3),
    accent: Color(0xFF60A5FA),
    success: Color(0xFF4ADE80),
    successSurface: Color(0xFF122B1E),
    warning: Color(0xFFFBBF24),
    warningSurface: Color(0xFF2D220D),
    danger: Color(0xFFF87171),
    dangerSurface: Color(0xFF2E1518),
    neutral: Color(0xFF98A2B3),
    neutralSurface: Color(0xFF1E2430),
  );

  @override
  AppColorTokens copyWith({
    Color? surface,
    Color? surfaceSubtle,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
    Color? success,
    Color? successSurface,
    Color? warning,
    Color? warningSurface,
    Color? danger,
    Color? dangerSurface,
    Color? neutral,
    Color? neutralSurface,
  }) {
    return AppColorTokens(
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      accent: accent ?? this.accent,
      success: success ?? this.success,
      successSurface: successSurface ?? this.successSurface,
      warning: warning ?? this.warning,
      warningSurface: warningSurface ?? this.warningSurface,
      danger: danger ?? this.danger,
      dangerSurface: dangerSurface ?? this.dangerSurface,
      neutral: neutral ?? this.neutral,
      neutralSurface: neutralSurface ?? this.neutralSurface,
    );
  }

  @override
  AppColorTokens lerp(AppColorTokens? other, double t) {
    if (other is! AppColorTokens) return this;
    return AppColorTokens(
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSurface: Color.lerp(successSurface, other.successSurface, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSurface: Color.lerp(dangerSurface, other.dangerSurface, t)!,
      neutral: Color.lerp(neutral, other.neutral, t)!,
      neutralSurface: Color.lerp(neutralSurface, other.neutralSurface, t)!,
    );
  }
}

/// Convenience accessor for reading [AppColorTokens] from any [BuildContext].
extension AppThemeContext on BuildContext {
  /// Returns the active [AppColorTokens] for the current theme brightness.
  AppColorTokens get colors =>
      Theme.of(this).extension<AppColorTokens>() ?? AppColorTokens.light;
}
