import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

class ThemeSettings {
  final ThemeMode mode;
  /// 7 levels: -3, -2, -1, 0 (default), +1, +2, +3
  final int fontLevel;

  const ThemeSettings({this.mode = ThemeMode.light, this.fontLevel = 0});

  double get fontScaleFactor => 1.0 + (fontLevel * 0.08);

  ThemeSettings copyWith({ThemeMode? mode, int? fontLevel}) => ThemeSettings(
        mode: mode ?? this.mode,
        fontLevel: (fontLevel ?? this.fontLevel).clamp(-3, 3),
      );
}

class ThemeNotifier extends StateNotifier<ThemeSettings> {
  static const _windowChannel = MethodChannel('count_marble/window_theme');

  ThemeNotifier() : super(const ThemeSettings()) {
    Future.microtask(() => _syncWindowsTitleBar(state.mode));
  }

  void _syncWindowsTitleBar(ThemeMode mode) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      _windowChannel
          .invokeMethod<void>('setDarkTitleBar', mode == ThemeMode.dark)
          .catchError((_) {});
    }
  }

  void toggleMode() {
    final next = state.mode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    state = state.copyWith(mode: next);
    _syncWindowsTitleBar(next);
  }

  void setFontLevel(int level) => state = state.copyWith(fontLevel: level.clamp(-3, 3));
  void increaseFont() => setFontLevel(state.fontLevel + 1);
  void decreaseFont() => setFontLevel(state.fontLevel - 1);
}

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeSettings>((ref) => ThemeNotifier());

class AppTheme {
  // Royal Gold + Deep Navy Palette (High Contrast WCAG AA/AAA)
  static const Color royalNavy = Color(0xFF0F1E3A);
  static const Color royalNavySurface = Color(0xFF172A4E);
  static const Color royalGold = Color(0xFFC8A24A);
  static const Color royalGoldSoft = Color(0xFFE7CA7E);
  static const Color ivoryBg = Color(0xFFF6F4EE);
  static const Color darkBg = Color(0xFF0B1324);
  static const Color darkCard = Color(0xFF131F36);

  static ThemeData lightTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: ivoryBg,
      colorScheme: const ColorScheme.light(
        primary: royalNavy,
        onPrimary: Colors.white,
        secondary: royalGold,
        onSecondary: royalNavy,
        surface: Colors.white,
        onSurface: Color(0xFF121826),
        outline: Color(0xFFDCD3BE),
      ),
    );
    return base.copyWith(
      textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(
        bodyColor: const Color(0xFF121826),
        displayColor: royalNavy,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: royalNavy,
        foregroundColor: royalGoldSoft,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 2,
        shadowColor: royalNavy.withOpacity(0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFE5DEC9)),
        ),
      ),
    );
  }

  static ThemeData darkTheme() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      colorScheme: const ColorScheme.dark(
        primary: royalGold,
        onPrimary: royalNavy,
        secondary: royalGoldSoft,
        onSecondary: royalNavy,
        surface: darkCard,
        onSurface: Color(0xFFF2F4F8),
        outline: Color(0xFF283A5E),
      ),
    );
    return base.copyWith(
      textTheme: GoogleFonts.cairoTextTheme(base.textTheme).apply(
        bodyColor: const Color(0xFFF2F4F8),
        displayColor: royalGoldSoft,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkCard,
        foregroundColor: royalGoldSoft,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: darkCard,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF243658)),
        ),
      ),
    );
  }
}
