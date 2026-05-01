import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity/core/app_colors.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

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
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        insetPadding: 24.padAll,
        // contentPadding: 18.padAll,
        actionsPadding: 14.padAll,
      ),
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
          error: Color(0xFFEF4444), // Red-500
          warning: Color(0xFFF59E0B), // Amber-500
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
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        insetPadding: 24.padAll,
        // contentPadding: 18.padAll,
        actionsPadding: 14.padAll,
      ),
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
          error: AppColors.error,
          warning: AppColors.warning,
          iconPrimary: AppColors.iconPrimary,
          iconDark: AppColors.iconDark,
        ),
      ],
    );
  }
}
