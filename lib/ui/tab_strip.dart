import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../services.dart';
import '../terminal/session.dart';
import 'app_menus.dart';
import 'widgets.dart';
import 'window_buttons.dart';

class TabStrip extends StatefulWidget {
  const TabStrip({
    super.key,
    required this.onNewTab,
    required this.onQuickCommands,
  });

  final VoidCallback onNewTab;
  final VoidCallback onQuickCommands;

  @override
  State<TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<TabStrip> {
  static const double _tabW = 174;
  static const double _titleH = 36;
  static const double _tabsH = 33;
  static const double _actionW = 34;

  final ScrollController _scroll = ScrollController();
  int _lastIndex = -1;
  int _lastCount = -1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  void _reveal(int index, double viewport) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final start = index * _tabW;
      final end = start + _tabW;
      final off = _scroll.offset;
      double? target;
      if (start < off) {
        target = start;
      } else if (end > off + viewport) {
        target = end - viewport;
      }
      if (target != null) {
        _scroll.jumpTo(target.clamp(0.0, _scroll.position.maxScrollExtent));
      }
    });
  }

  void _wheel(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || !_scroll.hasClients) return;
    final d = e.scrollDelta.dy != 0 ? e.scrollDelta.dy : e.scrollDelta.dx;
    _scroll.jumpTo(
        (_scroll.offset + d).clamp(0.0, _scroll.position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final manager = Services.sessions;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ListenableBuilder(
        listenable: manager,
        builder: (context, _) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _titleBar(context),
              LayoutBuilder(
                builder: (context, c) {
                  final n = manager.sessions.length;
                  final avail = math.max(0.0, c.maxWidth - 2 * _actionW);
                  final tabsW = math.min(n * _tabW, avail);
                  final overflow = n * _tabW > tabsW + 0.5;
                  if (_lastIndex != manager.activeIndex || _lastCount != n) {
                    _lastIndex = manager.activeIndex;
                    _lastCount = n;
                    _reveal(manager.activeIndex, tabsW);
                  }
                  return Container(
                    height: _tabsH,
                    decoration: BoxDecoration(
                      color: context.pal.surfaceLowest,
                      border: Border(
                        bottom: BorderSide(color: context.pal.border),
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: tabsW,
                          child: Listener(
                            onPointerSignal: _wheel,
                            child: ReorderableListView.builder(
                              scrollController: _scroll,
                              scrollDirection: Axis.horizontal,
                              buildDefaultDragHandles: false,
                              itemExtent: _tabW,
                              itemCount: n,
                              onReorderItem: manager.reorder,
                              proxyDecorator: (child, _, __) => Material(
                                color: Colors.transparent,
                                child: child,
                              ),
                              itemBuilder: (context, i) {
                                final s = manager.sessions[i];
                                return ReorderableDragStartListener(
                                  key: ValueKey(s.id),
                                  index: i,
                                  child: _TabChip(
                                    session: s,
                                    index: i,
                                    selected: i == manager.activeIndex,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        _TabAction(
                          glyph: '+',
                          tooltip: 'New tab (Ctrl+Shift+T)',
                          onTap: (_) => widget.onNewTab(),
                        ),
                        _TabAction(
                          glyph: '⋯',
                          tooltip: overflow
                              ? 'All tabs (${manager.sessions.length})'
                              : 'Tab actions',
                          badge: overflow ? manager.sessions.length : null,
                          onTap: (at) => AppMenus.tabList(context, at),
                        ),
                        Expanded(child: _dragArea(context)),
                      ],
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _titleBar(BuildContext context) {
    final p = context.pal;
    return Container(
      height: _titleH,
      decoration: BoxDecoration(
        color: p.surfaceLowest,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 150,
            child: DragToMoveArea(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: _toggleMaximize,
                onSecondaryTapDown: (d) =>
                    AppMenus.bar(context, d.globalPosition),
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    Text(
                      '>_',
                      style: TextStyle(
                        color: p.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Text(
                      'TERBIAN',
                      style: TextStyle(
                        color: p.foreground,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: _dragArea(context)),
          _ChromeButton(
            glyph: '⌘',
            tooltip: 'Quick commands (Ctrl+Shift+P)',
            onTap: (_) => widget.onQuickCommands(),
          ),
          _ChromeButton(
            glyph: '≡',
            tooltip: 'Menu',
            onTap: (at) => AppMenus.bar(context, at),
          ),
          Container(width: 1, height: 16, color: p.border),
          const Padding(
            padding: EdgeInsets.only(left: 10, right: 8),
            child: Center(child: WindowButtons()),
          ),
        ],
      ),
    );
  }

  Widget _dragArea(BuildContext context) {
    return Listener(
      onPointerDown: (e) {
        if (e.kind != PointerDeviceKind.mouse) return;
        if (e.buttons == kSecondaryMouseButton) {
          AppMenus.bar(context, e.position);
        } else if (e.buttons == kMiddleMouseButton) {
          widget.onNewTab();
        }
      },
      child: DragToMoveArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: _toggleMaximize,
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ChromeButton extends StatefulWidget {
  const _ChromeButton({
    required this.glyph,
    required this.tooltip,
    required this.onTap,
  });

  final String glyph;
  final String tooltip;
  final void Function(Offset below) onTap;

  @override
  State<_ChromeButton> createState() => _ChromeButtonState();
}

class _ChromeButtonState extends State<_ChromeButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final box = context.findRenderObject() as RenderBox;
            final at = box.localToGlobal(Offset(0, box.size.height + 2));
            widget.onTap(at);
          },
          child: Container(
            width: 38,
            height: TabStripHeight.title,
            decoration: BoxDecoration(
              color: _hover ? p.surfaceHigh : Colors.transparent,
              border: Border(
                left: BorderSide(color: p.border.withValues(alpha: 0.55)),
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              widget.glyph,
              style: TextStyle(
                color: _hover ? p.primary : p.muted,
                fontSize: widget.glyph == '+' ? 18 : 15,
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

class TabStripHeight {
  static const double title = _TabStripState._titleH;
  static const double tabs = _TabStripState._tabsH;
}

class _TabAction extends StatefulWidget {
  const _TabAction({
    required this.glyph,
    required this.tooltip,
    required this.onTap,
    this.badge,
  });

  final String glyph;
  final String tooltip;
  final int? badge;
  final void Function(Offset below) onTap;

  @override
  State<_TabAction> createState() => _TabActionState();
}

class _TabActionState extends State<_TabAction> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final box = context.findRenderObject() as RenderBox;
            final at = box.localToGlobal(Offset(0, box.size.height + 2));
            widget.onTap(at);
          },
          child: Container(
            width: _TabStripState._actionW,
            height: TabStripHeight.tabs,
            decoration: BoxDecoration(
              color: _hover ? p.surfaceHigh : Colors.transparent,
              border: Border(
                right: BorderSide(color: p.border.withValues(alpha: 0.55)),
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  widget.glyph,
                  style: TextStyle(
                    color: _hover ? p.primary : p.muted,
                    fontSize: 18,
                    fontFamily: 'monospace',
                    height: 1,
                  ),
                ),
                if (widget.badge != null)
                  Positioned(
                    right: 3,
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      color: p.primary,
                      child: Text(
                        '${widget.badge}',
                        style: TextStyle(
                          color: p.onPrimary,
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabChip extends StatefulWidget {
  const _TabChip({
    required this.session,
    required this.index,
    required this.selected,
  });

  final TerbianSession session;
  final int index;
  final bool selected;

  @override
  State<_TabChip> createState() => _TabChipState();
}

class _TabChipState extends State<_TabChip> {
  bool _hover = false;

  Future<void> _rename() async {
    final s = widget.session;
    final name = await askText(context,
        title: 'Rename tab', initial: s.title, hint: 'Tab name');
    if (name != null) s.rename(name);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = widget.session;
    final selected = widget.selected;
    final number = (widget.index + 1).toString().padLeft(2, '0');
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final busy = s.title.contains(' · ');
        return Tooltip(
          message: s.cwd == null || s.cwd!.isEmpty
              ? s.title
              : '${s.title}\n${s.cwd}',
          waitDuration: const Duration(milliseconds: 700),
          child: MouseRegion(
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: Listener(
              onPointerDown: (e) {
                if (e.kind != PointerDeviceKind.mouse) return;
                if (e.buttons == kSecondaryMouseButton) {
                  AppMenus.tab(context, s, e.position);
                } else if (e.buttons == kMiddleMouseButton) {
                  Services.sessions.close(s);
                }
              },
              child: GestureDetector(
                onTap: () => Services.sessions.select(widget.index),
                onDoubleTap: _rename,
                onLongPressStart: (d) =>
                    AppMenus.tab(context, s, d.globalPosition),
                child: Container(
                  decoration: BoxDecoration(
                    color: selected
                        ? p.background
                        : (_hover ? p.surfaceLow : p.surfaceLowest),
                    border: Border(
                      top: BorderSide(
                        color: selected ? p.primary : Colors.transparent,
                        width: 2,
                      ),
                      right: BorderSide(
                        color: p.border.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  padding: const EdgeInsets.only(left: 9, right: 2),
                  child: Row(
                    children: [
                      Text(
                        number,
                        style: TextStyle(
                          color: selected ? p.primary : p.subtle,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? p.foreground : p.muted,
                            fontSize: 11.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                      if (busy && !(selected || _hover))
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.only(right: 9),
                          color: p.primary,
                        ),
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => Services.sessions.close(s),
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: Center(
                              child: Text(
                                '×',
                                style: TextStyle(
                                  color: (selected || _hover)
                                      ? p.foreground
                                      : Colors.transparent,
                                  fontSize: 15,
                                  fontFamily: 'monospace',
                                  height: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
