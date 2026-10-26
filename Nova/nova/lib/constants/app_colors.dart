import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Core Theme Colors
  static const Color primary =
      Color(0xFFD32F2F); // High-Visibility emergency red
  static const Color secondary = Color(0xFF1976D2); // Calm safety blue
  static const Color accent = Color(0xFF8E24AA); // AI Purple

  // Light Mode Palette
  static const Color backgroundLight = Color(0xFFF8F9FA);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color textPrimaryLight = Color(0xFF212121);
  static const Color textSecondaryLight = Color(0xFF666666);
  static const Color cardShadowLight = Color(0x0A000000);

  // Dark Mode Palette
  static const Color backgroundDark = Color(0xFF121212);
  static const Color surfaceDark = Color(0xFF1E1E1E);
  static const Color textPrimaryDark = Color(0xFFF5F5F5);
  static const Color textSecondaryDark = Color(0xFFB0B0B0);
  static const Color cardShadowDark = Color(0x33000000);

  // Utility colors
  static const Color error = Color(0xFFC62828);
  static const Color success = Color(0xFF388E3C);
  static const Color warning = Color(0xFFF57C00);
  static const Color info = Color(0xFF0288D1);

  static const Color statusSafe = Color(0xFF2E7D32);
  static const Color statusNormal = Color(0xFF1976D2);
  static const Color statusAlert = Color(0xFFD32F2F);
}
