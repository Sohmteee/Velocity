import 'package:flutter/material.dart';
import 'package:gitpilot/core/app_colors.dart';
import 'package:gitpilot/core/theme/semantic_theme_colors.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static ThemeData get light {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        surface: Colors.white,
      ),
      useMaterial3: true,
      textTheme: GoogleFonts.lexendTextTheme(ThemeData.light().textTheme),
      extensions: [
        const SemanticThemeColors(
          primary: AppColors.primary,
          primaryWithOpacity: Color(0x1A195de6),
          background: Colors.white,
          sidebarBackground: Color(0xFFF1F5F9), // Slate-100
          cardBackground: Colors.white,
          hoverBackground: Color(0xFFE2E8F0), // Slate-200
          textPrimary: Color(0xFF0F172A), // Slate-900
          textSecondary: Color(0xFF64748B), // Slate-500
          textDark: Colors.white, // Inverted for light theme
          border: Color(0xFFE2E8F0), // Slate-200
          borderDashed: Color(0xFFCBD5E1), // Slate-300
          success: Colors.green,
          iconPrimary: Color(0xFF0F172A), // Slate-900
          iconDark: Colors.white, // Inverted
        ),
      ],
    );
  }

  static ThemeData get dark {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        surface: AppColors.cardBackground,
      ),
      useMaterial3: true,
      textTheme: GoogleFonts.lexendTextTheme(ThemeData.dark().textTheme),
      extensions: [
        const SemanticThemeColors(
          primary: AppColors.primary,
          primaryWithOpacity: AppColors.primaryWithOpacity,
          background: AppColors.background,
          sidebarBackground: AppColors.sidebarBackground,
          cardBackground: AppColors.cardBackground,
          hoverBackground: AppColors.hoverBackground,
          textPrimary: AppColors.textPrimary,
          textSecondary: AppColors.textSecondary,
          textDark: AppColors.textDark,
          border: AppColors.border,
          borderDashed: AppColors.borderDashed,
          success: AppColors.success,
          iconPrimary: AppColors.iconPrimary,
          iconDark: AppColors.iconDark,
        ),
      ],
    );
  }
}
