import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Extension on BuildContext for easy theme access
extension ThemeExtension on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get textTheme => Theme.of(this).textTheme;
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  Size get screenSize => MediaQuery.of(this).size;
  double get screenWidth => MediaQuery.of(this).size.width;
  double get screenHeight => MediaQuery.of(this).size.height;
  EdgeInsets get padding => MediaQuery.of(this).padding;
}

/// Extension on double for match % display
extension MatchExtension on double {
  String get matchLabel {
    if (this >= 90) return 'Perfect Match';
    if (this >= 80) return 'Great Match';
    if (this >= 70) return 'Good Match';
    if (this >= 60) return 'Fair Match';
    return 'Low Match';
  }

  Color get matchColor {
    if (this >= 80) return const Color(0xFF22C55E);
    if (this >= 60) return AppColors.accentAmber;
    return AppColors.accentRed;
  }

  LinearGradient get matchGradient => AppColors.matchGradient(this);
}

/// Extension on int for formatting
extension IntExtension on int {
  String get compact {
    if (this >= 1000000) return '${(this / 1000000).toStringAsFixed(1)}M';
    if (this >= 1000) return '${(this / 1000).toStringAsFixed(1)}K';
    return toString();
  }
}

/// Extension on String for avatar fallback
extension StringExtension on String {
  String get initials {
    final parts = trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return isNotEmpty ? this[0].toUpperCase() : '?';
  }
}

/// Extension on DateTime for chat timestamps
extension DateTimeExtension on DateTime {
  String get chatTime {
    final now = DateTime.now();
    final diff = now.difference(this);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${hour}:${minute.toString().padLeft(2, '0')} ${hour >= 12 ? 'pm' : 'am'}';
    if (diff.inDays == 1) return 'Yesterday';
    return '$day/$month/$year';
  }

  String get messageTime =>
      '${hour % 12 == 0 ? 12 : hour % 12}:${minute.toString().padLeft(2, '0')} ${hour >= 12 ? 'pm' : 'am'}';
}
