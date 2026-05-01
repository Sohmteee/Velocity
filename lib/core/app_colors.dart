import 'package:flutter/material.dart';

class AppColors {
  // Primary Brand Colors
  static const Color primary = Color(0xFF195de6);
  static const Color primaryWithOpacity = Color(0x1A195de6); // ~10% opacity

  // Background Colors
  static const Color background = Color(0xFF111621);
  static const Color sidebarBackground = Color(
    0x800F172A,
  ); // Slate-900 with ~50% opacity
  static const Color cardBackground = Color(
    0x800F172A,
  ); // Slate-900 with ~50% opacity
  static const Color hoverBackground = Color(0xFF1E293B); // Slate-800

  // Text Colors
  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xFF94A3B8); // Slate-400
  static const Color textDark = Color(0xFF0F172A); // Slate-900

  // Border & Divider Colors
  static const Color border = Color(0x1AFFFFFF); // White with ~10% opacity
  static const Color borderDashed = Color(
    0x33FFFFFF,
  ); // White with ~20% opacity

  // Status Colors
  static const Color success = Colors.greenAccent;
  static const Color error = Color(0xFFEF4444); // Red-500
  static const Color warning = Color(0xFFF59E0B); // Amber-500

  // Icon Colors
  static const Color iconPrimary = Colors.white;
  static const Color iconDark = Color(0xFF0F172A);
}
