import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/motion.dart';
import '../core/palette.dart';
import '../core/terminal_themes.dart';
import '../services.dart';

sealed class MenuEntry {
  const MenuEntry();
}

class MenuAction extends MenuEntry {
  const MenuAction({
    required this.icon,
    required this.label,
    this.onTap,
    this.shortcut,
    this.enabled = true,
    this.danger = false,
    this.checked = false,
    this.children,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final String? shortcut;
  final bool enabled;
  final bool danger;
  final bool checked;
  final List<MenuEntry>? children;
}

class MenuDivider extends MenuEntry {
  const MenuDivider();
}

class MenuHeader extends MenuEntry {
  const MenuHeader(this.label);
  final String label;
}

class MenuIconRow extends MenuEntry {
  const MenuIconRow(this.actions);
  final List<MenuAction> actions;
}

class MenuCustom extends MenuEntry {
  const MenuCustom(this.builder);
  final WidgetBuilder builder;
}

Future<void> showTbMenu(
  BuildContext context,
  Offset position,
  List<MenuEntry> entries, {
  double width = 268,
}) async {
  final chosen =
      await Navigator.of(context, rootNavigator: true).push<VoidCallback>(
    _TbMenuRoute(position: position, entries: entries, width: width),
  );
  if (!context.mounted) return;
  chosen?.call();
}

class _TbMenuRoute extends PopupRoute<VoidCallback> {
  _TbMenuRoute(
      {required this.position, required this.entries, required this.width});

  final Offset position;
  final List<MenuEntry> entries;
  final double width;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Menu';

  @override
  Duration get transitionDuration => Motion.d(170);

  @override
  Duration get reverseTransitionDuration => Motion.d(110);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> secondary) {
    return _MenuPage(route: this, animation: animation);
  }
}

class _MenuPage extends StatefulWidget {
  const _MenuPage({required this.route, required this.animation});

  final _TbMenuRoute route;
  final Animation<double> animation;

  @override
  State<_MenuPage> createState() => _MenuPageState();
}

class _SubState {
  const _SubState(this.entries, this.itemRect, this.panelRect);
  final List<MenuEntry> entries;
  final Rect itemRect;
  final Rect panelRect;
}

class _MenuPageState extends State<_MenuPage> {
  final GlobalKey _panelKey = GlobalKey();
  _SubState? _sub;

  void _choose(VoidCallback? cb) =>
      Navigator.of(context).pop<VoidCallback>(cb ?? () {});

  void _closeSub() {
    if (_sub != null) setState(() => _sub = null);
  }

  void _openSub(BuildContext itemContext, MenuAction a) {
    final panelBox = _panelKey.currentContext?.findRenderObject() as RenderBox?;
    final itemBox = itemContext.findRenderObject() as RenderBox?;
    if (panelBox == null || itemBox == null) return;
    final panelRect = panelBox.localToGlobal(Offset.zero) & panelBox.size;
    final itemRect = itemBox.localToGlobal(Offset.zero) & itemBox.size;
    setState(() => _sub = _SubState(a.children!, itemRect, panelRect));
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final size = MediaQuery.of(context).size;
    final right = route.position.dx > size.width / 2;
    final bottom = route.position.dy > size.height / 2;
    final origin = Alignment(right ? 1 : -1, bottom ? 1 : -1);

    return ListenableBuilder(
      listenable: Services.settings,
      builder: (context, _) {
        final pal = TbPalette.fromTerminal(
            TbTerminalTheme.byId(Services.settings.themeId));
        return PaletteScope(
          palette: pal,
          child: Focus(
            autofocus: true,
            onKeyEvent: (_, e) {
              if (e is KeyDownEvent &&
                  e.logicalKey == LogicalKeyboardKey.escape) {
                Navigator.of(context).pop();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(),
                    onSecondaryTap: () => Navigator.of(context).pop(),
                    child: const SizedBox.expand(),
                  ),
                ),
                CustomSingleChildLayout(
                  delegate: _MainDelegate(route.position),
                  child: _animated(
                    origin,
                    _Panel(
                      key: _panelKey,
                      width: route.width,
                      entries: route.entries,
                      onChoose: _choose,
                      onHoverPlain: _closeSub,
                      onHoverSub: _openSub,
                      activeSub: _sub?.itemRect,
                    ),
                  ),
                ),
                if (_sub != null)
                  CustomSingleChildLayout(
                    key: ValueKey(_sub!.itemRect),
                    delegate: _SubDelegate(_sub!.itemRect, _sub!.panelRect),
                    child: _animated(
                      Alignment.topLeft,
                      _Panel(
                        width: 236,
                        entries: _sub!.entries,
                        onChoose: _choose,
                        onHoverPlain: () {},
                        onHoverSub: (_, __) {},
                      ),
                      quick: true,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _animated(Alignment origin, Widget child, {bool quick = false}) {
    if (quick) {
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Motion.d(130),
        curve: Motion.curve,
        builder: (_, v, c) => Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset((1 - v) * -6, 0), child: c),
        ),
        child: child,
      );
    }
    final curved = CurvedAnimation(
        parent: widget.animation,
        curve: Motion.curve,
        reverseCurve: Curves.easeIn);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
                begin: Offset(0, origin.y > 0 ? 0.02 : -0.02), end: Offset.zero)
            .animate(curved),
        child: child,
      ),
    );
  }
}

class _MainDelegate extends SingleChildLayoutDelegate {
  _MainDelegate(this.pos);
  final Offset pos;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints(maxWidth: c.maxWidth - 16, maxHeight: c.maxHeight - 16);

  @override
  Offset getPositionForChild(Size size, Size child) {
    double x = pos.dx;
    double y = pos.dy;
    if (x + child.width > size.width - 8) x = pos.dx - child.width;
    if (y + child.height > size.height - 8) y = pos.dy - child.height;
    x = x.clamp(
        8.0, (size.width - child.width - 8).clamp(8.0, double.infinity));
    y = y.clamp(
        8.0, (size.height - child.height - 8).clamp(8.0, double.infinity));
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_MainDelegate old) => old.pos != pos;
}

class _SubDelegate extends SingleChildLayoutDelegate {
  _SubDelegate(this.item, this.panel);
  final Rect item;
  final Rect panel;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints(maxWidth: c.maxWidth - 16, maxHeight: c.maxHeight - 16);

  @override
  Offset getPositionForChild(Size size, Size child) {
    double x = panel.right - 4;
    if (x + child.width > size.width - 8) x = panel.left - child.width + 4;
    double y = item.top - 8;
    if (y + child.height > size.height - 8) y = size.height - child.height - 8;
    if (y < 8) y = 8;
    return Offset(x.clamp(8.0, size.width), y);
  }

  @override
  bool shouldRelayout(_SubDelegate old) =>
      old.item != item || old.panel != panel;
}

class _Panel extends StatelessWidget {
  const _Panel({
    super.key,
    required this.width,
    required this.entries,
    required this.onChoose,
    required this.onHoverPlain,
    required this.onHoverSub,
    this.activeSub,
  });

  final double width;
  final List<MenuEntry> entries;
  final void Function(VoidCallback? cb) onChoose;
  final VoidCallback onHoverPlain;
  final void Function(BuildContext itemContext, MenuAction a) onHoverSub;
  final Rect? activeSub;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Material(
      color: Colors.transparent,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: p.surfaceLow,
          border: Border.all(color: p.border),
          boxShadow: const [
            BoxShadow(
                color: Color(0x99000000), offset: Offset(4, 4), blurRadius: 0),
          ],
        ),
        clipBehavior: Clip.hardEdge,
        padding: const EdgeInsets.all(4),
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final e in entries) _build(context, e, p)],
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(BuildContext context, MenuEntry e, TbPalette p) {
    switch (e) {
      case MenuDivider():
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
          child: Divider(
              height: 1, thickness: 1, color: p.border.withValues(alpha: 0.7)),
        );
      case MenuHeader():
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 4),
          child: Text(
            e.label.toUpperCase(),
            style: TextStyle(
                color: p.subtle,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2),
          ),
        );
      case MenuIconRow():
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              for (final a in e.actions)
                Expanded(
                  child: _IconTile(
                    action: a,
                    onTap: () => onChoose(a.onTap),
                    onHover: onHoverPlain,
                  ),
                ),
            ],
          ),
        );
      case MenuCustom():
        return MouseRegion(
            onEnter: (_) => onHoverPlain(), child: e.builder(context));
      case MenuAction():
        return _Tile(
          action: e,
          isOpenSub: activeSub != null && e.children != null,
          onTap: () => onChoose(e.onTap),
          onHoverPlain: onHoverPlain,
          onHoverSub: onHoverSub,
        );
    }
  }
}

class _Tile extends StatefulWidget {
  const _Tile({
    required this.action,
    required this.isOpenSub,
    required this.onTap,
    required this.onHoverPlain,
    required this.onHoverSub,
  });

  final MenuAction action;
  final bool isOpenSub;
  final VoidCallback onTap;
  final VoidCallback onHoverPlain;
  final void Function(BuildContext itemContext, MenuAction a) onHoverSub;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = widget.action;
    final hasSub = a.children != null;
    final enabled = a.enabled;
    final fg = !enabled
        ? p.subtle.withValues(alpha: 0.6)
        : (a.danger ? p.error : p.foreground);
    final iconColor = !enabled
        ? p.subtle.withValues(alpha: 0.5)
        : (a.danger ? p.error : p.primary);
    final lit = enabled && (_hover || (hasSub && widget.isOpenSub && _hover));
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) {
        setState(() => _hover = true);
        if (hasSub && enabled) {
          widget.onHoverSub(context, a);
        } else {
          widget.onHoverPlain();
        }
      },
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: !enabled
            ? null
            : hasSub
                ? () => widget.onHoverSub(context, a)
                : widget.onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          decoration: BoxDecoration(
            color: lit
                ? (a.danger
                    ? p.error.withValues(alpha: 0.14)
                    : p.primaryContainer)
                : Colors.transparent,
            border: Border(
              left: BorderSide(
                color: lit && !a.danger ? p.primary : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(a.icon,
                  size: 16,
                  color: lit && !a.danger ? p.onPrimaryContainer : iconColor),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  a.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: lit && !a.danger ? p.onPrimaryContainer : fg,
                    fontSize: 11.5,
                    fontWeight: a.checked ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (a.checked) Icon(Icons.check, size: 15, color: p.primary),
              if (a.shortcut != null && !hasSub)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(
                    a.shortcut!,
                    style: TextStyle(
                        color: p.subtle,
                        fontSize: 9.5,
                        fontFamily: 'monospace'),
                  ),
                ),
              if (hasSub) Icon(Icons.chevron_right, size: 16, color: p.subtle),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconTile extends StatefulWidget {
  const _IconTile(
      {required this.action, required this.onTap, required this.onHover});

  final MenuAction action;
  final VoidCallback onTap;
  final VoidCallback onHover;

  @override
  State<_IconTile> createState() => _IconTileState();
}

class _IconTileState extends State<_IconTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final a = widget.action;
    final on = a.enabled;
    final lit = on && _hover;
    return Tooltip(
      message: a.shortcut == null ? a.label : '${a.label}  (${a.shortcut})',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: on ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) {
          setState(() => _hover = true);
          widget.onHover();
        },
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? widget.onTap : null,
          child: Container(
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 1),
            decoration: BoxDecoration(
              color: lit
                  ? p.primaryContainer
                  : p.surfaceHighest.withValues(alpha: 0.55),
              border: Border.all(
                color: lit ? p.primary : p.border.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  a.icon,
                  size: 17,
                  color: !on
                      ? p.subtle.withValues(alpha: 0.5)
                      : (lit ? p.onPrimaryContainer : p.primary),
                ),
                const SizedBox(height: 3),
                Text(
                  a.label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 8.5,
                    letterSpacing: 0.4,
                    color: !on
                        ? p.subtle.withValues(alpha: 0.5)
                        : (lit ? p.onPrimaryContainer : p.muted),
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

class ThemeSwatches extends StatelessWidget {
  const ThemeSwatches({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = Services.settings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
          child: Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final t in TbTerminalTheme.all)
                Tooltip(
                  message: t.name,
                  waitDuration: const Duration(milliseconds: 350),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => s.themeId = t.id,
                      child: Container(
                        width: 26,
                        height: 26,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: s.themeId == t.id ? p.primary : p.border,
                            width: s.themeId == t.id ? 2 : 1,
                          ),
                        ),
                        child: ClipRect(
                          child: CustomPaint(
                            painter: _SwatchPainter(t),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter(this.t);
  final TbTerminalTheme t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(r, Paint()..color = t.background);
    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = t.cursor);
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.2, size.height * 0.2, size.width * 0.22,
          size.width * 0.22),
      Paint()..color = t.foreground,
    );
  }

  @override
  bool shouldRepaint(_SwatchPainter old) => old.t != t;
}

class FontSizeRow extends StatelessWidget {
  const FontSizeRow({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = Services.settings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        Widget btn(IconData icon, String tip, VoidCallback onTap) => Tooltip(
              message: tip,
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  width: 28,
                  height: 26,
                  decoration: BoxDecoration(
                    color: p.surfaceHighest.withValues(alpha: 0.7),
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(icon, size: 15, color: p.primary),
                ),
              ),
            );
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
          child: Row(
            children: [
              Icon(Icons.format_size, size: 16, color: p.primary),
              const SizedBox(width: 9),
              Expanded(
                child: Text('FONT SIZE',
                    style: TextStyle(
                        color: p.foreground,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8)),
              ),
              btn(Icons.remove, 'Smaller  (Ctrl+-)',
                  () => s.fontSize = s.fontSize - 1),
              SizedBox(
                width: 36,
                child: Text(
                  s.fontSize.round().toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: p.foreground,
                      fontSize: 11.5,
                      fontFamily: 'monospace'),
                ),
              ),
              btn(Icons.add, 'Bigger  (Ctrl+=)',
                  () => s.fontSize = s.fontSize + 1),
              const SizedBox(width: 4),
              btn(Icons.restart_alt, 'Reset  (Ctrl+0)', () => s.fontSize = 14),
            ],
          ),
        );
      },
    );
  }
}
