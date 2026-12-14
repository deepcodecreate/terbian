import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'core/palette.dart';
import 'core/settings.dart';
import 'core/terminal_themes.dart';
import 'services.dart';
import 'ui/home_page.dart';

const _uiFont = 'monospace';
const _uiFallback = [
  'JetBrains Mono',
  'Fira Code',
  'Cascadia Code',
  'Source Code Pro',
  'DejaVu Sans Mono',
  'Noto Sans Mono',
  'Liberation Mono',
  'Vazirmatn',
  'Noto Sans Arabic',
];

ButtonStyle _flat(TbPalette pal) => ButtonStyle(
      splashFactory: NoSplash.splashFactory,
      shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
      textStyle: const WidgetStatePropertyAll(TextStyle(
        fontFamily: _uiFont,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      )),
      overlayColor: WidgetStateProperty.resolveWith<Color?>(
        (states) => states.contains(WidgetState.focused)
            ? pal.primary.withValues(alpha: 0.18)
            : Colors.transparent,
      ),
    );

class _ThemeCache {
  static String? key;
  static TbPalette? palette;
  static ThemeData? theme;

  static void resolve(AppSettings s) {
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final accent = Services.accent.value;
    final k = [
      s.themeId,
      s.themeMode.name,
      s.colorSource.name,
      s.seed.toARGB32(),
      s.paletteStyle.name,
      s.contrast,
      s.pureBlack,
      brightness.name,
      accent?.toARGB32(),
    ].join('|');
    if (k == key) return;
    key = k;
    final pal = TbPalette.resolve(
        s, TbTerminalTheme.byId(s.themeId), brightness, accent);
    final base = pal.toTheme();
    const sharp = RoundedRectangleBorder();
    final sharpSide = RoundedRectangleBorder(
      side: BorderSide(color: pal.border.withValues(alpha: 0.9)),
    );
    palette = pal;
    theme = base.copyWith(
      popupMenuTheme: PopupMenuThemeData(
        color: pal.surfaceLow,
        surfaceTintColor: Colors.transparent,
        shape: sharpSide,
        textStyle:
            TextStyle(color: pal.foreground, fontSize: 13, fontFamily: _uiFont),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: pal.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        shape: sharpSide,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: pal.surfaceHighest,
          border: Border.all(color: pal.border),
        ),
        textStyle: TextStyle(
          color: pal.foreground,
          fontSize: 11.5,
          fontFamily: _uiFont,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      ),
      chipTheme: base.chipTheme.copyWith(shape: sharp),
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      textTheme: base.textTheme.apply(
        fontFamily: _uiFont,
        fontFamilyFallback: _uiFallback,
      ),
      primaryTextTheme: base.primaryTextTheme.apply(
        fontFamily: _uiFont,
        fontFamilyFallback: _uiFallback,
      ),
      iconButtonTheme: IconButtonThemeData(style: _flat(pal)),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: sharp,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ).merge(_flat(pal)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: sharp).merge(_flat(pal)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: sharp,
          side: BorderSide(color: pal.border),
        ).merge(_flat(pal)),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        overlayColor: Colors.transparent,
        overlayShape: SliderComponentShape.noOverlay,
      ),
      switchTheme: SwitchThemeData(
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? pal.onPrimary
              : pal.subtle,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? pal.primary
              : pal.surfaceHighest,
        ),
        trackOutlineColor: WidgetStatePropertyAll(pal.border),
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: Radius.zero,
        thickness: const WidgetStatePropertyAll(8),
        thumbColor: WidgetStatePropertyAll(pal.subtle.withValues(alpha: 0.55)),
        trackColor: WidgetStatePropertyAll(pal.surfaceLow),
      ),
      dividerTheme: DividerThemeData(color: pal.border, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: pal.surfaceHighest,
        contentTextStyle: TextStyle(
            color: pal.foreground, fontFamily: _uiFont, fontSize: 12.5),
        shape: sharp,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class TerbianApp extends StatelessWidget {
  const TerbianApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Services.settings;
    return ListenableBuilder(
      listenable: Listenable.merge([s, Services.accent]),
      builder: (context, _) {
        _ThemeCache.resolve(s);
        final palette = _ThemeCache.palette!;
        final theme = _ThemeCache.theme!;
        return MaterialApp(
          title: 'Terbian',
          debugShowCheckedModeBanner: false,
          navigatorKey: Services.navigatorKey,
          theme: theme,
          darkTheme: theme,
          themeMode: ThemeMode.light,
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return PaletteScope(
              palette: palette,
              child: MediaQuery(
                data: mq.copyWith(textScaler: TextScaler.linear(s.textScale)),
                child: DragToResizeArea(
                  resizeEdgeSize: 6,
                  child: ColoredBox(
                    color: palette.background,
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          },
          home: const HomePage(),
        );
      },
    );
  }
}
