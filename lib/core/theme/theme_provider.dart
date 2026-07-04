import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_colors.dart';

class ThemeProvider extends ChangeNotifier {
  static const String _themeKey = 'user_theme_mode';
  ThemeMode _themeMode = ThemeMode.dark; // Default is dark theme

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  ThemeProvider() {
    _loadThemeFromPrefs();
  }

  Future<void> _loadThemeFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedThemeString = prefs.getString(_themeKey);
      if (savedThemeString != null) {
        if (savedThemeString == 'light') {
          _themeMode = ThemeMode.light;
          AppColors.setToLight();
        } else {
          _themeMode = ThemeMode.dark;
          AppColors.setToDark();
        }
      } else {
        // Default is dark
        _themeMode = ThemeMode.dark;
        AppColors.setToDark();
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading theme from prefs: $e');
    }
  }

  Future<void> toggleTheme(bool dark) async {
    _themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    
    // Update AppColors static variables
    if (dark) {
      AppColors.setToDark();
    } else {
      AppColors.setToLight();
    }
    
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themeKey, dark ? 'dark' : 'light');
    } catch (e) {
      debugPrint('Error saving theme to prefs: $e');
    }
  }
}
