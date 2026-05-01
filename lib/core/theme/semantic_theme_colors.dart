import 'package:flutter/material.dart';

@immutable
class SemanticThemeColors extends ThemeExtension<SemanticThemeColors> {
  final Color primary;
  final Color primaryWithOpacity;
  final Color background;
  final Color sidebarBackground;
  final Color cardBackground;
  final Color hoverBackground;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDark;
  final Color border;
  final Color borderDashed;
  final Color success;
  final Color error;
  final Color warning;
  final Color iconPrimary;
  final Color iconDark;

  const SemanticThemeColors({
    required this.primary,
    required this.primaryWithOpacity,
    required this.background,
    required this.sidebarBackground,
    required this.cardBackground,
    required this.hoverBackground,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDark,
    required this.border,
    required this.borderDashed,
    required this.success,
    required this.error,
    required this.warning,
    required this.iconPrimary,
    required this.iconDark,
  });

  @override
  SemanticThemeColors copyWith({
    Color? primary,
    Color? primaryWithOpacity,
    Color? background,
    Color? sidebarBackground,
    Color? cardBackground,
    Color? hoverBackground,
    Color? textPrimary,
    Color? textSecondary,
    Color? textDark,
    Color? border,
    Color? borderDashed,
    Color? success,
    Color? error,
    Color? warning,
    Color? iconPrimary,
    Color? iconDark,
  }) {
    return SemanticThemeColors(
      primary: primary ?? this.primary,
      primaryWithOpacity: primaryWithOpacity ?? this.primaryWithOpacity,
      background: background ?? this.background,
      sidebarBackground: sidebarBackground ?? this.sidebarBackground,
      cardBackground: cardBackground ?? this.cardBackground,
      hoverBackground: hoverBackground ?? this.hoverBackground,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textDark: textDark ?? this.textDark,
      border: border ?? this.border,
      borderDashed: borderDashed ?? this.borderDashed,
      success: success ?? this.success,
      error: error ?? this.error,
      warning: warning ?? this.warning,
      iconPrimary: iconPrimary ?? this.iconPrimary,
      iconDark: iconDark ?? this.iconDark,
    );
  }

  @override
  SemanticThemeColors lerp(
    ThemeExtension<SemanticThemeColors>? other,
    double t,
  ) {
    if (other is! SemanticThemeColors) {
      return this;
    }
    return SemanticThemeColors(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryWithOpacity: Color.lerp(
        primaryWithOpacity,
        other.primaryWithOpacity,
        t,
      )!,
      background: Color.lerp(background, other.background, t)!,
      sidebarBackground: Color.lerp(
        sidebarBackground,
        other.sidebarBackground,
        t,
      )!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      hoverBackground: Color.lerp(hoverBackground, other.hoverBackground, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textDark: Color.lerp(textDark, other.textDark, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderDashed: Color.lerp(borderDashed, other.borderDashed, t)!,
      success: Color.lerp(success, other.success, t)!,
      error: Color.lerp(error, other.error, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      iconPrimary: Color.lerp(iconPrimary, other.iconPrimary, t)!,
      iconDark: Color.lerp(iconDark, other.iconDark, t)!,
    );
  }
}

// Extension on BuildContext for easy access
extension SemanticThemeColorsExtension on BuildContext {
  SemanticThemeColors get semanticColors =>
      Theme.of(this).extension<SemanticThemeColors>()!;
}
