import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:xterm/xterm.dart';

import '../core/error_hints.dart';
import '../core/settings.dart';
import '../core/terminal_themes.dart';
import '../services.dart';
import '../terminal/session.dart';
import 'app_menus.dart';
import 'background.dart';
import 'watermark.dart';

class BlinkClock {
  static final ValueNotifier<bool> on = ValueNotifier(true);
  static Timer? _timer;

  static void sync(bool enabled) {
    if (enabled && _timer == null) {
      _timer = Timer.periodic(
          const Duration(milliseconds: 530), (_) => on.value = !on.value);
    } else if (!enabled && _timer != null) {
      _timer!.cancel();
      _timer = null;
      on.value = true;
    }
  }
}

const _monoFallback = [
  'DejaVu Sans Mono',
  'Noto Sans Mono',
  'Liberation Mono',
  'Noto Sans Mono CJK SC',
  'Noto Color Emoji',
  'Symbols Nerd Font Mono',
  'monospace',
];

const _transparentCursor = Color(0x00000000);
final _hiddenCursorThemes = <String, TerminalTheme>{};

class TerminalPane extends StatefulWidget {
  const TerminalPane({
    super.key,
    required this.session,
    required this.active,
    required this.onQuickCommands,
    required this.onNewTab,
  });

  final TerbianSession session;
  final bool active;
  final VoidCallback onQuickCommands;
  final VoidCallback onNewTab;

  @override
  State<TerminalPane> createState() => _TerminalPaneState();
}

class _TerminalPaneState extends State<TerminalPane>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flash;
  final GlobalKey<TerminalViewState> _terminalKey =
      GlobalKey<TerminalViewState>();
  Timer? _edgeScroll;
  Offset? _dragStart;
  Offset? _dragLast;
  CellOffset? _edgeAnchor;
  int _lastBell = 0;
  TerminalStyle? _style;
  String? _styleFamily;
  double? _styleSize;
  double? _styleHeight;

  @override
  void initState() {
    super.initState();
    _flash = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 180));
    _lastBell = widget.session.bell.value;
    widget.session.bell.addListener(_onBell);
    if (widget.active) _focusSoon();
  }

  @override
  void didUpdateWidget(TerminalPane old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _focusSoon();
  }

  @override
  void dispose() {
    _stopEdgeScroll();
    widget.session.bell.removeListener(_onBell);
    _flash.dispose();
    super.dispose();
  }

  void _focusSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) widget.session.focusNode.requestFocus();
    });
  }

  void _onBell() {
    if (widget.session.bell.value == _lastBell) return;
    _lastBell = widget.session.bell.value;
    if (Services.settings.visualBell && mounted) _flash.forward(from: 0);
  }

  Future<void> _contextMenu(Offset global) => AppMenus.terminal(
        context,
        widget.session,
        global,
        onQuickCommands: widget.onQuickCommands,
        onNewTab: widget.onNewTab,
      );

  void _stopEdgeScroll() {
    _edgeScroll?.cancel();
    _edgeScroll = null;
  }

  void _resetDrag() {
    _stopEdgeScroll();
    _dragStart = null;
    _dragLast = null;
    _edgeAnchor = null;
  }

  void _onPointerDown(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.mouse) return;
    if (e.buttons == kSecondaryMouseButton) {
      _contextMenu(e.position);
    } else if (e.buttons == kMiddleMouseButton) {
      widget.session.pasteClipboard();
    } else if (e.buttons == kPrimaryMouseButton) {
      _stopEdgeScroll();
      _dragStart = e.position;
      _dragLast = e.position;
      _edgeAnchor = null;
    }
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (_dragStart == null) return;
    if (e.buttons & kPrimaryMouseButton == 0) {
      _resetDrag();
      return;
    }
    _dragLast = e.position;
    _updateEdgeScroll();
  }

  void _onPointerUp(PointerUpEvent e) {
    _resetDrag();
    if (Services.settings.copyOnSelect &&
        e.kind == PointerDeviceKind.mouse &&
        widget.session.hasSelection) {
      widget.session.copySelection();
    }
  }

  void _updateEdgeScroll() {
    final state = _terminalKey.currentState;
    final start = _dragStart;
    final pointer = _dragLast;
    if (state == null || start == null || pointer == null) return;
    if ((pointer - start).distance < 4) return;
    final render = state.renderTerminal;
    final local = render.globalToLocal(pointer);
    final h = render.size.height;
    final zone = h < 160 ? 20.0 : 32.0;
    if (local.dy >= zone && local.dy <= h - zone) {
      _stopEdgeScroll();
      _edgeAnchor = null;
      return;
    }
    _edgeAnchor ??= render.getCellOffset(render.globalToLocal(start));
    _edgeScroll ??= Timer.periodic(
      const Duration(milliseconds: 28),
      (_) => _edgeTick(),
    );
    _applyEdgeSelection();
  }

  void _edgeTick() {
    final state = _terminalKey.currentState;
    final pointer = _dragLast;
    final scroll = widget.session.scroll;
    if (state == null || pointer == null || !scroll.hasClients) {
      _stopEdgeScroll();
      return;
    }
    final render = state.renderTerminal;
    final local = render.globalToLocal(pointer);
    final h = render.size.height;
    final zone = h < 160 ? 20.0 : 32.0;
    if (local.dy >= zone && local.dy <= h - zone) {
      _stopEdgeScroll();
      return;
    }
    final depth = local.dy < zone
        ? ((zone - local.dy) / zone).clamp(0.0, 1.0)
        : ((local.dy - (h - zone)) / zone).clamp(0.0, 1.0);
    final delta = local.dy < zone ? -(3 + 17 * depth) : 3 + 17 * depth;
    final position = scroll.position;
    final target = (position.pixels + delta)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    final moved = target != position.pixels;
    if (moved) scroll.jumpTo(target);
    _applyEdgeSelection();
    if (!moved) _stopEdgeScroll();
  }

  void _applyEdgeSelection() {
    final state = _terminalKey.currentState;
    final pointer = _dragLast;
    final anchor = _edgeAnchor;
    if (state == null || pointer == null || anchor == null) return;
    final render = state.renderTerminal;
    final local = render.globalToLocal(pointer);
    final bounded = Offset(
      local.dx.clamp(0.0, render.size.width),
      local.dy.clamp(0.0, render.size.height),
    );
    final extent = render.getCellOffset(bounded);
    final buffer = widget.session.terminal.buffer;
    widget.session.controller.setSelection(
      buffer.createAnchorFromOffset(anchor),
      buffer.createAnchorFromOffset(extent),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Services.settings,
      builder: (context, _) => _buildPane(context),
    );
  }

  TerminalStyle _styleFor(AppSettings settings) {
    if (_style == null ||
        _styleFamily != settings.fontFamily ||
        _styleSize != settings.fontSize ||
        _styleHeight != settings.lineHeight) {
      _styleFamily = settings.fontFamily;
      _styleSize = settings.fontSize;
      _styleHeight = settings.lineHeight;
      _style = TerminalStyle(
        fontSize: settings.fontSize,
        height: settings.lineHeight,
        fontFamily: settings.fontFamily,
        fontFamilyFallback: _monoFallback,
      );
    }
    return _style!;
  }

  Widget _buildPane(BuildContext context) {
    final settings = Services.settings;
    BlinkClock.sync(settings.cursorBlink);
    final theme = TbTerminalTheme.byId(settings.themeId);
    final hiddenCursorTheme = _hiddenCursorThemes.putIfAbsent(
      theme.id,
      () => theme.toXterm(cursorOverride: _transparentCursor),
    );

    final terminalView = TerminalView(
      key: _terminalKey,
      widget.session.terminal,
      controller: widget.session.controller,
      focusNode: widget.session.focusNode,
      scrollController: widget.session.scroll,
      theme: hiddenCursorTheme,
      textStyle: _styleFor(settings),
      padding: EdgeInsets.all(settings.padding.toDouble()),
      cursorType: TerminalCursorType.block,
      alwaysShowCursor: false,
      autofocus: widget.active,
      backgroundOpacity: 0,
    );

    final view = Stack(
      fit: StackFit.expand,
      children: [
        terminalView,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _CursorPainter(
                  session: widget.session,
                  shape: settings.cursorShape,
                  blink: settings.cursorBlink,
                  color: theme.cursor,
                  cell: _cellSize(context, settings),
                  padding: settings.padding.toDouble(),
                  repaint: Listenable.merge([
                    widget.session.output,
                    widget.session.scroll,
                    widget.session.focusNode,
                    BlinkClock.on,
                  ]),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
            child:
                BackgroundLayer(settings: settings, color: theme.background)),
        RepaintBoundary(
          child: WatermarkLayer(
            config: WatermarkConfig.fromSettings(settings),
            foreground: theme.foreground,
            accent: theme.cursor,
            autoEmblem: Services.distro.emblemId,
          ),
        ),
        Listener(
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: (_) => _resetDrag(),
          onPointerSignal: (e) {
            if (e is PointerScrollEvent &&
                HardwareKeyboard.instance.isControlPressed) {
              settings.fontSize =
                  settings.fontSize + (e.scrollDelta.dy < 0 ? 1 : -1);
            }
          },
          child: view,
        ),
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _flash,
            builder: (_, __) => ColoredBox(
              color: theme.foreground.withValues(
                  alpha:
                      (1 - _flash.value) * 0.16 * (_flash.isAnimating ? 1 : 0)),
            ),
          ),
        ),
        Positioned(
          left: 10,
          right: 10,
          bottom: 10,
          child: HintBanner(session: widget.session),
        ),
      ],
    );
  }
}

Size _cellSize(BuildContext context, AppSettings settings) {
  final style = TextStyle(
    fontSize: settings.fontSize,
    height: settings.lineHeight,
    fontFamily: settings.fontFamily,
    fontFamilyFallback: _monoFallback,
  );
  const probe = 'mmmmmmmmmm';
  final builder = ui.ParagraphBuilder(style.getParagraphStyle())
    ..pushStyle(
        style.getTextStyle(textScaler: MediaQuery.textScalerOf(context)))
    ..addText(probe);
  final paragraph = builder.build()
    ..layout(const ui.ParagraphConstraints(width: double.infinity));
  final size =
      Size(paragraph.maxIntrinsicWidth / probe.length, paragraph.height);
  paragraph.dispose();
  return size;
}

class _CursorPainter extends CustomPainter {
  _CursorPainter({
    required this.session,
    required this.shape,
    required this.blink,
    required this.color,
    required this.cell,
    required this.padding,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final TerbianSession session;
  final CursorShape shape;
  final bool blink;
  final Color color;
  final Size cell;
  final double padding;

  @override
  void paint(Canvas canvas, Size size) {
    final terminal = session.terminal;
    if (!terminal.cursorVisibleMode) return;
    if (blink && !BlinkClock.on.value) return;
    final scroll = session.scroll;
    if (!scroll.hasClients) return;

    final buffer = terminal.buffer;
    final x = padding + buffer.cursorX * cell.width;
    final y = (padding +
            buffer.absoluteCursorY * cell.height -
            scroll.position.pixels)
        .truncateToDouble();
    if (y < -cell.height || y > size.height) return;

    final focused = session.focusNode.hasFocus;
    final paint = Paint()
      ..color = color
      ..style = focused ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 1;

    if (!focused) {
      canvas.drawRect(
          Rect.fromLTWH(x + 0.5, y + 0.5, cell.width - 1, cell.height - 1),
          paint);
      return;
    }
    switch (shape) {
      case CursorShape.bar:
        canvas.drawRect(Rect.fromLTWH(x, y, 2, cell.height), paint);
      case CursorShape.underline:
        canvas.drawRect(
            Rect.fromLTWH(x, y + cell.height - 2, cell.width, 2), paint);
      case CursorShape.block:
        canvas.drawRect(Rect.fromLTWH(x, y, cell.width, cell.height), paint);
    }
  }

  @override
  bool shouldRepaint(_CursorPainter old) =>
      old.shape != shape ||
      old.blink != blink ||
      old.color != color ||
      old.cell != cell ||
      old.padding != padding ||
      old.session != session;
}

class HintBanner extends StatelessWidget {
  const HintBanner({super.key, required this.session});

  final TerbianSession session;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return ValueListenableBuilder<Hint?>(
      valueListenable: session.hint,
      builder: (_, hint, __) {
        if (hint == null) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Container(
              decoration: BoxDecoration(
                color: p.surfaceHigh,
                border: Border(
                  top: BorderSide(color: p.border),
                  right: BorderSide(color: p.border),
                  bottom: BorderSide(color: p.border),
                  left: BorderSide(color: p.primary, width: 3),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    offset: Offset(4, 4),
                    blurRadius: 0,
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        color: p.primary,
                        alignment: Alignment.center,
                        child: Text('!',
                            style: TextStyle(
                                color: p.onPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(hint.title,
                            style: TextStyle(
                                color: p.foreground,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2)),
                      ),
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: session.dismissHint,
                          child: Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            child: Text('×',
                                style: TextStyle(
                                    color: p.subtle,
                                    fontSize: 17,
                                    fontFamily: 'monospace')),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 29, top: 4, right: 8),
                    child: Text(hint.body,
                        style: TextStyle(
                            color: p.muted, fontSize: 11.5, height: 1.5)),
                  ),
                  if (hint.actions.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 29, top: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final a in hint.actions)
                            _HintButton(
                              action: a,
                              onTap: () {
                                session.runCommand(a.command, enter: a.run);
                                session.dismissHint();
                                session.focusNode.requestFocus();
                              },
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HintButton extends StatefulWidget {
  const _HintButton({required this.action, required this.onTap});

  final HintAction action;
  final VoidCallback onTap;

  @override
  State<_HintButton> createState() => _HintButtonState();
}

class _HintButtonState extends State<_HintButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: widget.action.command,
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: _hover ? p.primaryContainer : Colors.transparent,
              border:
                  Border.all(color: _hover ? p.primary : p.border, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.action.run ? '>' : '~',
                    style: TextStyle(
                        color: p.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace')),
                const SizedBox(width: 6),
                Text(widget.action.label,
                    style: TextStyle(
                        color: p.foreground,
                        fontSize: 11,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
