import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // We define dynamic values that can be changed by ThemeProvider.
  // Active Colors (default is dark theme)
  static Color background = const Color(0xFF080808);
  static Color surface = const Color(0xFF141414);
  static Color surfaceLight = const Color(0xFF1E1E1E);
  static Color cardBg = const Color(0xFF1A1A1A);
  static Color inputBg = const Color(0xFF1C1C1E);

  // Primary Accents
  static Color accentRed = const Color(0xFFB91C1C);
  static Color accentRedLight = const Color(0xFFEF4444);
  static Color accentAmber = const Color(0xFFF59E0B);
  static Color accentPurple = const Color(0xFF7C3AED);
  static Color accentPurpleLight = const Color(0xFF8B5CF6);

  // Text
  static Color textPrimary = const Color(0xFFFFFFFF);
  static Color textSecondary = const Color(0xFF9CA3AF);
  static Color textMuted = const Color(0xFF6B7280);
  static Color textHint = const Color(0xFF4B5563);

  // Status
  static Color onlineGreen = const Color(0xFF22C55E);
  static Color offlineGray = const Color(0xFF6B7280);

  // Story ring colors
  static Color storyRingRed = const Color(0xFFEF4444);
  static Color storyRingPurple = const Color(0xFF8B5CF6);
  static Color storyRingAmber = const Color(0xFFF59E0B);
  static Color storyRingBlue = const Color(0xFF3B82F6);

  // Gradients
  static LinearGradient followGradient = const LinearGradient(
    colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static LinearGradient redGradient = const LinearGradient(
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
  static Color divider = const Color(0xFF2A2A2A);
  static Color border = const Color(0xFF2D2D2D);

  // Methods to swap active colors
  static void setToDark() {
    background = const Color(0xFF080808);
    surface = const Color(0xFF141414);
    surfaceLight = const Color(0xFF1E1E1E);
    cardBg = const Color(0xFF1A1A1A);
    inputBg = const Color(0xFF1C1C1E);

    accentRed = const Color(0xFFB91C1C);
    accentRedLight = const Color(0xFFEF4444);
    accentAmber = const Color(0xFFF59E0B);
    accentPurple = const Color(0xFF7C3AED);
    accentPurpleLight = const Color(0xFF8B5CF6);

    textPrimary = const Color(0xFFFFFFFF);
    textSecondary = const Color(0xFF9CA3AF);
    textMuted = const Color(0xFF6B7280);
    textHint = const Color(0xFF4B5563);

    divider = const Color(0xFF2A2A2A);
    border = const Color(0xFF2D2D2D);

    followGradient = const LinearGradient(
      colors: [Color(0xFF7C3AED), Color(0xFFF59E0B)],
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    );

    redGradient = const LinearGradient(
      colors: [Color(0xFF991B1B), Color(0xFF1A0000)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
  }

  static void setToLight() {
    // Instagram-like white light mode colors
    background = const Color(0xFFFFFFFF); // Pure white background
    surface = const Color(0xFFFAFAFA); // Off-white/very light grey surface (like Instagram's secondary background)
    surfaceLight = const Color(0xFFF0F0F0); // Subtle contrast surface
    cardBg = const Color(0xFFFFFFFF); // White cards
    inputBg = const Color(0xFFEFEFEF); // Light grey input fields (like Instagram search/input field background)

    // Vibrant accents, slightly adjusted for better visibility on white backgrounds
    accentRed = const Color(0xFFE1306C); // Instagram pinkish-red accent
    accentRedLight = const Color(0xFFFD1D1D); // Gradient red accent
    accentAmber = const Color(0xFFF77737); // Warm amber
    accentPurple = const Color(0xFF833AB4); // Purple accent
    accentPurpleLight = const Color(0xFFC13584); // Instagram gradient highlight purple

    // Text colors
    textPrimary = const Color(0xFF262626); // Dark charcoal black (Instagram text primary)
    textSecondary = const Color(0xFF737373); // Medium grey (Instagram secondary text)
    textMuted = const Color(0xFF8E8E8E); // Light grey
    textHint = const Color(0xFF9A9A9A); // Hint text

    divider = const Color(0xFFDBDBDB); // Light grey dividers (Instagram standard divider)
    border = const Color(0xFFDBDBDB); // Light borders

    followGradient = const LinearGradient(
      colors: [Color(0xFF833AB4), Color(0xFFF77737)], // Instagram gradient style
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
    );

    redGradient = const LinearGradient(
      colors: [Color(0xFFFFCCD5), Color(0xFFFFF0F3)], // Light reddish gradient instead of black
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
  }
}
