import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Backgrounds
  static const Color background = Color(0xFF080808);
  static const Color surface = Color(0xFF141414);
  static const Color surfaceLight = Color(0xFF1E1E1E);
  static const Color cardBg = Color(0xFF1A1A1A);
  static const Color inputBg = Color(0xFF1C1C1E);

  // Primary Accents
  static const Color accentRed = Color(0xFFB91C1C);
  static const Color accentRedLight = Color(0xFFEF4444);
  static const Color accentAmber = Color(0xFFF59E0B);
  static const Color accentPurple = Color(0xFF7C3AED);
  static const Color accentPurpleLight = Color(0xFF8B5CF6);

  // Text
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color textMuted = Color(0xFF6B7280);
  static const Color textHint = Color(0xFF4B5563);

  // Status
  static const Color onlineGreen = Color(0xFF22C55E);
  static const Color offlineGray = Color(0xFF6B7280);

  // Story ring colors
  static const Color storyRingRed = Color(0xFFEF4444);
  static const Color storyRingPurple = Color(0xFF8B5CF6);
  static const Color storyRingAmber = Color(0xFFF59E0B);
  static const Color storyRingBlue = Color(0xFF3B82F6);

  // Gradients
  static const LinearGradient followGradient = LinearGradient(
    colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient redGradient = LinearGradient(
    colors: [Color(0xFF991B1B), Color(0xFF1A0000)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient cardOverlay = LinearGradient(
    colors: [Colors.transparent, Color(0xCC000000)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient profileGradient = LinearGradient(
    colors: [Color(0xFF7C3AED), Color(0xFFB91C1C), Color(0xFFF59E0B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Match % gradient
  static LinearGradient matchGradient(double percent) {
    if (percent >= 80) {
      return const LinearGradient(
        colors: [Color(0xFF7C3AED), Color(0xFF22C55E)],
      );
    } else if (percent >= 60) {
      return const LinearGradient(
        colors: [Color(0xFF3B82F6), Color(0xFF7C3AED)],
      );
    } else {
      return const LinearGradient(
        colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
      );
    }
  }

  // Dividers / borders
  static const Color divider = Color(0xFF2A2A2A);
  static const Color border = Color(0xFF2D2D2D);
}
