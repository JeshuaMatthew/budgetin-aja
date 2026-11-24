import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color background = Color(0xFFF6F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFEEF1F6);
  static const Color border = Color(0xFFE3E7F0);

  static const Color primary = Color(0xFF1F6FEB);
  static const Color primarySoft = Color(0xFFEBF2FE);

  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textTertiary = Color(0xFF6B7280);

  static const Color income = Color(0xFF0E9F6E);
  static const Color incomeSoft = Color(0xFFE7F7F1);

  static const Color expense = Color(0xFFE02424);
  static const Color expenseSoft = Color(0xFFFDECEC);

  static const Color safe = Color(0xFF0E9F6E);
  static const Color safeSoft = Color(0xFFE7F7F1);

  static const Color warning = Color(0xFFD97706);
  static const Color warningSoft = Color(0xFFFEF3C7);

  static const Color risk = Color(0xFFE02424);
  static const Color riskSoft = Color(0xFFFDECEC);

  static const List<Color> palette = <Color>[
    Color(0xFF1F6FEB),
    Color(0xFF0E9F6E),
    Color(0xFF7C3AED),
    Color(0xFFD97706),
    Color(0xFFEC4899),
    Color(0xFF0891B2),
    Color(0xFF64748B),
    Color(0xFFEA580C),
    Color(0xFF2563EB),
    Color(0xFF059669),
  ];

  static Color colorAt(int index) {
    if (palette.isEmpty) return primary;
    final int safeIndex = index < 0 ? 0 : index % palette.length;
    return palette[safeIndex];
  }
}
