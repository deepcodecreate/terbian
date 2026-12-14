import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../services.dart';

class WindowButtons extends StatefulWidget {
  const WindowButtons({super.key, this.height = 26});

  final double height;

  @override
  State<WindowButtons> createState() => _WindowButtonsState();
}

class _WindowButtonsState extends State<WindowButtons> with WindowListener {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((v) {
      if (mounted) setState(() => _maximized = v);
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final edge = p.border.withValues(alpha: 0.7);
    final h = widget.height;
    Widget gap() => Container(width: 1, height: h, color: edge);
    return Container(
      height: h,
      decoration: BoxDecoration(border: Border.all(color: edge)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _WinButton(
            glyph: '─',
            tooltip: 'Minimize',
            width: 34,
            height: h,
            hover: p.surfaceHighest,
            color: p.foreground,
            onTap: windowManager.minimize,
          ),
          gap(),
          _WinButton(
            glyph: _maximized ? '▣' : '□',
            tooltip: _maximized ? 'Restore' : 'Maximize',
            width: 34,
            height: h,
            hover: p.surfaceHighest,
            color: p.foreground,
            onTap: () async {
              if (await windowManager.isMaximized()) {
                await windowManager.unmaximize();
              } else {
                await windowManager.maximize();
              }
            },
          ),
          gap(),
          _WinButton(
            glyph: '×',
            tooltip: 'Close',
            width: 34,
            height: h,
            hover: p.error,
            hoverColor: p.dark ? Colors.black : Colors.white,
            color: p.muted,
            onTap: windowManager.close,
          ),
        ],
      ),
    );
  }
}

class _WinButton extends StatefulWidget {
  const _WinButton({
    required this.glyph,
    required this.tooltip,
    required this.width,
    required this.height,
    required this.hover,
    required this.color,
    required this.onTap,
    this.hoverColor,
  });

  final String glyph;
  final String tooltip;
  final double width;
  final double height;
  final Color hover;
  final Color color;
  final Color? hoverColor;
  final VoidCallback onTap;

  @override
  State<_WinButton> createState() => _WinButtonState();
}

class _WinButtonState extends State<_WinButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: widget.width,
            height: widget.height,
            color: _hover ? widget.hover : Colors.transparent,
            alignment: Alignment.center,
            child: Text(
              widget.glyph,
              style: TextStyle(
                color:
                    _hover ? (widget.hoverColor ?? widget.color) : widget.color,
                fontSize: widget.glyph == '×' ? 16 : 12,
                fontFamily: 'monospace',
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
