import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// THEME NOTIFIER
// A lightweight ValueNotifier — no extra packages needed.
// Access anywhere:  ThemeNotifier.instance.setDark(true/false)
// ─────────────────────────────────────────────────────────────────────────────

class ThemeNotifier extends ValueNotifier<ThemeMode> {
  ThemeNotifier._() : super(ThemeMode.system);

  /// Singleton — import this file and call ThemeNotifier.instance anywhere.
  static final ThemeNotifier instance = ThemeNotifier._();

  /// Call once in main() BEFORE runApp(). Reads the saved preference.
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('themeMode');
    switch (saved) {
      case 'dark':
        instance.value = ThemeMode.dark;
        break;
      case 'light':
        instance.value = ThemeMode.light;
        break;
      default:
        instance.value = ThemeMode.system; // first launch default
    }
  }

  bool get isDark  => value == ThemeMode.dark;
  bool get isLight => value == ThemeMode.light;

  /// Switch between dark ↔ light.
  Future<void> toggle() async {
    await setMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  /// Set explicitly: true = dark, false = light.
  Future<void> setDark(bool dark) async {
    await setMode(dark ? ThemeMode.dark : ThemeMode.light);
  }

  /// Set any ThemeMode and persist it.
  Future<void> setMode(ThemeMode mode) async {
    value = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', mode.name); // 'dark' | 'light' | 'system'
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// APP THEMES
// ─────────────────────────────────────────────────────────────────────────────

class AppTheme {
  static const _cardRadius = BorderRadius.all(Radius.circular(15));

  // ── Light Theme ─────────────────────────────────────────────────────────────
  static ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: Colors.blue.shade700,
    scaffoldBackgroundColor: const Color(0xFFF4F6FB),
    colorScheme: ColorScheme.light(
      primary: Colors.blue.shade700,
      secondary: Colors.purple.shade700,
      surface: Colors.white,
    ),
    appBarTheme: AppBarTheme(
      elevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.blue.shade700,
      titleTextStyle: const TextStyle(
        color: Colors.black87,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    cardTheme: const CardThemeData(
      elevation: 4,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: _cardRadius),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
            ? Colors.purple.shade700
            : Colors.grey,
      ),
      trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
            ? Colors.purple.shade200
            : Colors.grey.shade300,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    dividerColor: Colors.grey.shade200,
  );

  // ── Dark Theme ──────────────────────────────────────────────────────────────
  static ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: Colors.blue.shade300,
    scaffoldBackgroundColor: const Color(0xFF0D1117),
    colorScheme: ColorScheme.dark(
      primary: Colors.blue.shade300,
      secondary: Colors.purple.shade300,
      surface: const Color(0xFF161B27),
    ),
    appBarTheme: AppBarTheme(
      elevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.blue.shade300,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    cardTheme: const CardThemeData(
      elevation: 4,
      color: Color(0xFF161B27),
      shape: RoundedRectangleBorder(borderRadius: _cardRadius),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
            ? Colors.purple.shade300
            : Colors.grey,
      ),
      trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
            ? Colors.purple.shade800
            : Colors.grey.shade700,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
    ),
    dividerColor: Colors.white12,
  );
}