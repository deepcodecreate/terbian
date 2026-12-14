import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

enum AppThemeMode { system, light, dark }

enum ColorSource { terminal, system, seed }

enum PaletteStyle { tonalSpot, vibrant, expressive, neutral, monochrome }

enum CursorShape { block, bar, underline }

enum WmStyle { faint, emboss, glow }

enum WmPosition { center, corner }

enum BgFit { cover, contain, stretch, tile }

enum StartDir { home, current }

T _enumOf<T extends Enum>(List<T> values, Object? raw, T fallback) {
  if (raw is String) {
    for (final v in values) {
      if (v.name == raw) return v;
    }
  }
  return fallback;
}

class AppSettings extends ChangeNotifier {
  AppSettings._();

  static final AppSettings instance = AppSettings._();

  static const defaultSeed = 0xFFD70A53;

  final Map<String, Object?> _v = {};
  Timer? _saveTimer;
  late final File _file;

  static String configDir() {
    final xdg = Platform.environment['XDG_CONFIG_HOME'];
    final home = Platform.environment['HOME'] ?? '.';
    final base = (xdg != null && xdg.isNotEmpty) ? xdg : '$home/.config';
    return '$base/terbian';
  }

  String get filePath => _file.path;

  Future<void> load() async {
    final dir = Directory(configDir());
    if (!dir.existsSync()) dir.createSync(recursive: true);
    _file = File('${dir.path}/settings.json');
    if (_file.existsSync()) {
      try {
        final decoded = jsonDecode(await _file.readAsString());
        if (decoded is Map) {
          _v.addAll(decoded.map((k, v) => MapEntry(k.toString(), v)));
        }
      } catch (_) {}
    }
  }

  void _set(String key, Object? value) {
    if (value == null) {
      _v.remove(key);
    } else {
      _v[key] = value;
    }
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), _flush);
  }

  Future<void> _flush() async {
    try {
      await _file.writeAsString(const JsonEncoder.withIndent('  ').convert(_v));
    } catch (_) {}
  }

  Future<void> reset() async {
    _v.clear();
    notifyListeners();
    await _flush();
  }

  String _s(String k, String d) => _v[k] is String ? _v[k] as String : d;
  bool _b(String k, bool d) => _v[k] is bool ? _v[k] as bool : d;
  int _i(String k, int d) => _v[k] is num ? (_v[k] as num).toInt() : d;
  double _d(String k, double d) => _v[k] is num ? (_v[k] as num).toDouble() : d;

  String get themeId => _s('terminal_theme', 'termux');
  set themeId(String v) => _set('terminal_theme', v);

  double get fontSize => _d('font_size_sp', 14).clamp(8, 40).toDouble();
  set fontSize(double v) => _set('font_size_sp', v.clamp(8, 40).toDouble());

  String get fontFamily => _s('font_family', 'monospace');
  set fontFamily(String v) => _set('font_family', v);

  double get lineHeight => _d('line_height', 1.2).clamp(1.0, 1.8).toDouble();
  set lineHeight(double v) => _set('line_height', v);

  int get padding => _i('terminal_padding', 8).clamp(0, 32);
  set padding(int v) => _set('terminal_padding', v);

  int get scrollback => _i('scrollback', 5000).clamp(500, 100000);
  set scrollback(int v) => _set('scrollback', v);

  bool get cursorBlink => _b('cursor_blink', false);
  set cursorBlink(bool v) => _set('cursor_blink', v);

  CursorShape get cursorShape =>
      _enumOf(CursorShape.values, _v['cursor_style'], CursorShape.block);
  set cursorShape(CursorShape v) => _set('cursor_style', v.name);

  bool get extraKeys => _b('extra_keys', false);
  set extraKeys(bool v) => _set('extra_keys', v);

  bool get visualBell => _b('visual_bell', true);
  set visualBell(bool v) => _set('visual_bell', v);

  bool get copyOnSelect => _b('copy_on_select', false);
  set copyOnSelect(bool v) => _set('copy_on_select', v);

  bool get closeOnExit => _b('close_on_exit', true);
  set closeOnExit(bool v) => _set('close_on_exit', v);

  bool get exitOnLastTab => _b('exit_on_last_tab', true);
  set exitOnLastTab(bool v) => _set('exit_on_last_tab', v);

  bool get smartHints => _b('smart_hints', true);
  set smartHints(bool v) => _set('smart_hints', v);

  String get shell => _s('shell', '');
  set shell(String v) => _set('shell', v.isEmpty ? null : v);

  StartDir get startDir =>
      _enumOf(StartDir.values, _v['start_dir'], StartDir.home);
  set startDir(StartDir v) => _set('start_dir', v.name);

  String get promptId => _s('prompt_style', 'kali');
  set promptId(String v) => _set('prompt_style', v);

  String get wmEmblem => _s('wm_emblem', 'none');
  set wmEmblem(String v) => _set('wm_emblem', v);

  WmStyle get wmStyle =>
      _enumOf(WmStyle.values, _v['wm_style'], WmStyle.emboss);
  set wmStyle(WmStyle v) => _set('wm_style', v.name);

  WmPosition get wmPosition =>
      _enumOf(WmPosition.values, _v['wm_position'], WmPosition.center);
  set wmPosition(WmPosition v) => _set('wm_position', v.name);

  int get wmStrength => _i('wm_strength', 22).clamp(5, 60);
  set wmStrength(int v) => _set('wm_strength', v);

  int get wmSize => _i('wm_size', 62).clamp(30, 100);
  set wmSize(int v) => _set('wm_size', v);

  String get bgImage => _s('bg_image', '');
  set bgImage(String v) => _set('bg_image', v.isEmpty ? null : v);

  int get bgOpacity => _i('bg_opacity', 100).clamp(0, 100);
  set bgOpacity(int v) => _set('bg_opacity', v);

  int get bgBlur => _i('bg_blur', 0).clamp(0, 40);
  set bgBlur(int v) => _set('bg_blur', v);

  int get bgDim => _i('bg_dim', 35).clamp(0, 90);
  set bgDim(int v) => _set('bg_dim', v);

  BgFit get bgFit => _enumOf(BgFit.values, _v['bg_fit'], BgFit.cover);
  set bgFit(BgFit v) => _set('bg_fit', v.name);

  int get terminalOpacity => _i('terminal_opacity', 55).clamp(0, 100);
  set terminalOpacity(int v) => _set('terminal_opacity', v);

  AppThemeMode get themeMode =>
      _enumOf(AppThemeMode.values, _v['ap_theme_mode'], AppThemeMode.dark);
  set themeMode(AppThemeMode v) => _set('ap_theme_mode', v.name);

  ColorSource get colorSource =>
      _enumOf(ColorSource.values, _v['ap_color_source'], ColorSource.terminal);
  set colorSource(ColorSource v) => _set('ap_color_source', v.name);

  Color get seed => Color(_i('ap_seed', defaultSeed));
  set seed(Color c) => _set('ap_seed', c.toARGB32() | 0xFF000000);

  PaletteStyle get paletteStyle => _enumOf(
      PaletteStyle.values, _v['ap_palette_style'], PaletteStyle.tonalSpot);
  set paletteStyle(PaletteStyle v) => _set('ap_palette_style', v.name);

  int get contrast => _i('ap_contrast', 0).clamp(0, 2);
  set contrast(int v) => _set('ap_contrast', v);

  bool get pureBlack => _b('ap_pure_black', true);
  set pureBlack(bool v) => _set('ap_pure_black', v);

  double get textScale => _d('ap_text_scale', 1).clamp(0.85, 1.3).toDouble();
  set textScale(double v) => _set('ap_text_scale', v);

  List<Map<String, String>> get quickCommands {
    final raw = _v['quick_commands'];
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (e is Map)
          {
            'name': (e['name'] ?? '').toString(),
            'command': (e['command'] ?? '').toString(),
          }
    ];
  }

  bool get hasQuickCommands => _v['quick_commands'] is List;

  set quickCommands(List<Map<String, String>> items) =>
      _set('quick_commands', items);
}
