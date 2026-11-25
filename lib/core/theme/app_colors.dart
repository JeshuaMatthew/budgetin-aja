import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Material 3 Expressive Tonal Surfaces (soft tinted canvas + layered containers)
  static const Color background = Color(0xFFF4F6FF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFEEF1FF);
  static const Color surfaceMuted = Color(0xFFE4E9FF);
  static const Color surfaceContainerHigh = Color(0xFFD9E0FA);
  static const Color border = Color(0xFFD4DCF5);

  // Expressive Primary, Secondary & Tertiary Color Roles
  static const Color primary = Color(0xFF2855FF);
  static const Color primaryDeep = Color(0xFF1534B8);
  static const Color primarySoft = Color(0xFFDCE4FF);
  static const Color onPrimaryContainer = Color(0xFF0A1D66);

  static const Color tertiary = Color(0xFF7B3FE4);
  static const Color tertiarySoft = Color(0xFFEEE3FF);
  static const Color onTertiaryContainer = Color(0xFF33106D);

  // Typography Hierarchy
  static const Color textPrimary = Color(0xFF0E152B);
  static const Color textSecondary = Color(0xFF434C6B);
  static const Color textTertiary = Color(0xFF646F8F);

  // Vibrant Semantic Financial States
  static const Color income = Color(0xFF009A6B);
  static const Color incomeSoft = Color(0xFFD1F7E9);
  static const Color onIncomeContainer = Color(0xFF024430);

  static const Color expense = Color(0xFFE11D48);
  static const Color expenseSoft = Color(0xFFFFE4EA);
  static const Color onExpenseContainer = Color(0xFF730A23);

  static const Color safe = Color(0xFF009A6B);
  static const Color safeSoft = Color(0xFFD1F7E9);

  static const Color warning = Color(0xFFE06D06);
  static const Color warningSoft = Color(0xFFFFEBD2);
  static const Color onWarningContainer = Color(0xFF5E2B00);

  static const Color risk = Color(0xFFE11D48);
  static const Color riskSoft = Color(0xFFFFE4EA);

  static const List<Color> palette = [
    Color(0xFF2855FF),
    Color(0xFF009A6B),
    Color(0xFF7B3FE4),
    Color(0xFFE06D06),
    Color(0xFFDB2777),
    Color(0xFF0891B2),
    Color(0xFF5B6587),
    Color(0xFFEA580C),
    Color(0xFF4F46E5),
    Color(0xFF059669),
  ];

  static Color colorAt(int index) {
    final safeIndex = index < 0 ? 0 : index % palette.length;
    return palette[safeIndex];
  }
}
