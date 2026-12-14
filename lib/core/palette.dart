import 'dart:io';

import 'package:flutter/material.dart';

import 'settings.dart';
import 'terminal_themes.dart';

Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

class TbPalette {
  const TbPalette({
    required this.dark,
    required this.background,
    required this.surfaceLowest,
    required this.surfaceLow,
    required this.surface,
    required this.surfaceHigh,
    required this.surfaceHighest,
    required this.border,
    required this.foreground,
    required this.muted,
    required this.subtle,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.error,
  });

  final bool dark;
  final Color background;
  final Color surfaceLowest;
  final Color surfaceLow;
  final Color surface;
  final Color surfaceHigh;
  final Color surfaceHighest;
  final Color border;
  final Color foreground;
  final Color muted;
  final Color subtle;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color secondaryContainer;
  final Color onSecondaryContainer;
  final Color error;

  static TbPalette resolve(
    AppSettings s,
    TbTerminalTheme theme,
    Brightness platform,
    Color? systemAccent,
  ) {
    final dark = switch (s.themeMode) {
      AppThemeMode.dark => true,
      AppThemeMode.light => false,
      AppThemeMode.system => platform == Brightness.dark,
    };
    TbPalette p;
    switch (s.colorSource) {
      case ColorSource.terminal:
        p = fromTerminal(theme);
      case ColorSource.system:
        p = fromSeed(systemAccent ?? s.seed, s.paletteStyle, dark, s.pureBlack,
            s.contrast);
      case ColorSource.seed:
        p = fromSeed(s.seed, s.paletteStyle, dark, s.pureBlack, s.contrast);
    }
    return s.colorSource == ColorSource.terminal
        ? p._withContrast(s.contrast)
        : p;
  }

  static TbPalette fromTerminal(TbTerminalTheme t) {
    final bg = t.background;
    final fg = t.foreground;
    final dark = t.isDark;
    return TbPalette(
      dark: dark,
      background: bg,
      surfaceLowest: mix(bg, Colors.black, dark ? 0.35 : 0),
      surfaceLow: mix(bg, fg, 0.03),
      surface: mix(bg, fg, 0.06),
      surfaceHigh: mix(bg, fg, 0.12),
      surfaceHighest: mix(bg, fg, 0.17),
      border: mix(bg, fg, 0.22),
      foreground: fg,
      muted: mix(fg, bg, 0.25),
      subtle: mix(fg, bg, 0.48),
      primary: t.cursor,
      onPrimary: t.cursorText,
      primaryContainer: mix(bg, t.cursor, 0.35),
      onPrimaryContainer: fg,
      secondaryContainer: mix(bg, fg, 0.12),
      onSecondaryContainer: fg,
      error: dark ? const Color(0xFFF2B8B5) : const Color(0xFFB3261E),
    );
  }

  static TbPalette fromSeed(
    Color seed,
    PaletteStyle style,
    bool dark,
    bool pureBlack,
    int contrast,
  ) {
    final variant = switch (style) {
      PaletteStyle.tonalSpot => DynamicSchemeVariant.tonalSpot,
      PaletteStyle.vibrant => DynamicSchemeVariant.vibrant,
      PaletteStyle.expressive => DynamicSchemeVariant.expressive,
      PaletteStyle.neutral => DynamicSchemeVariant.neutral,
      PaletteStyle.monochrome => DynamicSchemeVariant.monochrome,
    };
    final cs = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: dark ? Brightness.dark : Brightness.light,
      dynamicSchemeVariant: variant,
      contrastLevel: contrast * 0.5,
    );
    var p = TbPalette(
      dark: dark,
      background: cs.surface,
      surfaceLowest: cs.surfaceContainerLowest,
      surfaceLow: cs.surfaceContainerLow,
      surface: cs.surfaceContainer,
      surfaceHigh: cs.surfaceContainerHigh,
      surfaceHighest: cs.surfaceContainerHighest,
      border: cs.outlineVariant,
      foreground: cs.onSurface,
      muted: cs.onSurfaceVariant,
      subtle: mix(cs.onSurfaceVariant, cs.surface, 0.35),
      primary: cs.primary,
      onPrimary: cs.onPrimary,
      primaryContainer: cs.primaryContainer,
      onPrimaryContainer: cs.onPrimaryContainer,
      secondaryContainer: cs.secondaryContainer,
      onSecondaryContainer: cs.onSecondaryContainer,
      error: cs.error,
    );
    if (dark && pureBlack) p = p._toBlack();
    return p;
  }

  TbPalette _toBlack() => _copy(
        background: Colors.black,
        surfaceLowest: Colors.black,
        surfaceLow: mix(Colors.black, surfaceLow, 0.5),
        surface: mix(Colors.black, surface, 0.55),
      );

  TbPalette _withContrast(int level) {
    if (level <= 0) return this;
    final k = level * 0.5;
    return _copy(
      muted: mix(muted, foreground, 0.25 * k),
      subtle: mix(subtle, foreground, 0.35 * k),
      border: mix(border, foreground, 0.2 * k),
    );
  }

  TbPalette _copy({
    Color? background,
    Color? surfaceLowest,
    Color? surfaceLow,
    Color? surface,
    Color? muted,
    Color? subtle,
    Color? border,
  }) =>
      TbPalette(
        dark: dark,
        background: background ?? this.background,
        surfaceLowest: surfaceLowest ?? this.surfaceLowest,
        surfaceLow: surfaceLow ?? this.surfaceLow,
        surface: surface ?? this.surface,
        surfaceHigh: surfaceHigh,
        surfaceHighest: surfaceHighest,
        border: border ?? this.border,
        foreground: foreground,
        muted: muted ?? this.muted,
        subtle: subtle ?? this.subtle,
        primary: primary,
        onPrimary: onPrimary,
        primaryContainer: primaryContainer,
        onPrimaryContainer: onPrimaryContainer,
        secondaryContainer: secondaryContainer,
        onSecondaryContainer: onSecondaryContainer,
        error: error,
      );

  ThemeData toTheme() {
    final scheme = ColorScheme(
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: primary,
      onSecondary: onPrimary,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: onSecondaryContainer,
      error: error,
      onError: dark ? Colors.black : Colors.white,
      surface: background,
      onSurface: foreground,
      onSurfaceVariant: muted,
      outline: subtle,
      outlineVariant: border,
      surfaceContainerLowest: surfaceLowest,
      surfaceContainerLow: surfaceLow,
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: surfaceHighest,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      fontFamilyFallback: const [
        'Vazirmatn',
        'Noto Sans',
        'Noto Sans Arabic',
        'Cantarell',
        'sans-serif',
      ],
      dividerColor: border,
      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
      splashFactory: InkRipple.splashFactory,
    );
  }
}

class SystemAccent {
  static Color? _cached;
  static bool _loaded = false;

  static const _gnome = <String, int>{
    'blue': 0xFF3584E4,
    'teal': 0xFF2190A4,
    'green': 0xFF3A944A,
    'yellow': 0xFFC88800,
    'orange': 0xFFED5B00,
    'red': 0xFFE62D42,
    'pink': 0xFFD56199,
    'purple': 0xFF9141AC,
    'slate': 0xFF6F8396,
  };

  static Color? get cached => _cached;

  static Future<Color?> read({bool force = false}) async {
    if (_loaded && !force) return _cached;
    _loaded = true;
    _cached = await _readGnome() ?? await _readKde();
    return _cached;
  }

  static Future<Color?> _readGnome() async {
    try {
      final r = await Process.run(
        'gsettings',
        ['get', 'org.gnome.desktop.interface', 'accent-color'],
      ).timeout(const Duration(seconds: 2));
      if (r.exitCode != 0) return null;
      final name = r.stdout.toString().replaceAll("'", '').trim();
      final v = _gnome[name];
      return v == null ? null : Color(v);
    } catch (_) {
      return null;
    }
  }

  static Future<Color?> _readKde() async {
    for (final tool in const ['kreadconfig6', 'kreadconfig5']) {
      try {
        final r = await Process.run(
          tool,
          [
            '--file',
            'kdeglobals',
            '--group',
            'General',
            '--key',
            'AccentColor'
          ],
        ).timeout(const Duration(seconds: 2));
        final parts = r.stdout.toString().trim().split(',');
        if (r.exitCode == 0 && parts.length >= 3) {
          final rgb = parts.take(3).map((e) => int.parse(e.trim())).toList();
          return Color.fromARGB(255, rgb[0], rgb[1], rgb[2]);
        }
      } catch (_) {}
    }
    return null;
  }
}
