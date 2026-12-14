import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../core/motion.dart';
import '../core/palette.dart';
import '../services.dart';
import 'window_buttons.dart';

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

Color ensureContrast(Color fg, Color bg, {double min = 4.5}) {
  if (contrastRatio(fg, bg) >= min) return fg;
  final target = bg.computeLuminance() < 0.5 ? Colors.white : Colors.black;
  for (var t = 0.1; t <= 1.0; t += 0.1) {
    final c = Color.lerp(fg, target, t)!;
    if (contrastRatio(c, bg) >= min) return c;
  }
  return target;
}

extension PaletteReadable on TbPalette {
  Color get bodyText => ensureContrast(muted, surface);

  Color get hintText => ensureContrast(subtle, surface);

  Color get pageHintText => ensureContrast(subtle, background);

  Color get accentText => ensureContrast(primary, background);

  Color get controlEdge => ensureContrast(subtle, surface, min: 3);
}

Future<void> _toggleMaximize() async {
  if (await windowManager.isMaximized()) {
    await windowManager.unmaximize();
  } else {
    await windowManager.maximize();
  }
}

class TbFocusable extends StatefulWidget {
  const TbFocusable({
    super.key,
    required this.child,
    this.onTap,
    this.inset = 0,
    this.toggled,
    this.selected,
    this.radio = false,
    this.autofocus = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double inset;
  final bool? toggled;
  final bool? selected;
  final bool radio;
  final bool autofocus;

  @override
  State<TbFocusable> createState() => _TbFocusableState();
}

class _TbFocusableState extends State<TbFocusable> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final enabled = widget.onTap != null;
    final i = widget.inset;
    final content = Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (_focus)
          Positioned(
            left: i,
            top: i,
            right: i,
            bottom: i,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: p.primary, width: 2),
                ),
              ),
            ),
          ),
      ],
    );
    return MergeSemantics(
      child: Semantics(
        button: enabled && widget.toggled == null && !widget.radio,
        toggled: widget.toggled,
        selected: widget.selected,
        inMutuallyExclusiveGroup: widget.radio ? true : null,
        enabled: enabled,
        onTap: widget.onTap,
        child: FocusableActionDetector(
          enabled: enabled,
          autofocus: widget.autofocus,
          mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
          onShowFocusHighlight: (v) => setState(() => _focus = v),
          actions: {
            ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
              widget.onTap?.call();
              return null;
            }),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: content,
          ),
        ),
      ),
    );
  }
}

class TbIconButton extends StatelessWidget {
  const TbIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
    this.size = 36,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: TbFocusable(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: 20, color: color ?? p.foreground),
        ),
      ),
    );
  }
}

class TbPageHeader extends StatelessWidget {
  const TbPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: p.surfaceLowest,
          border: Border(bottom: BorderSide(color: p.border)),
        ),
        child: Row(
          children: [
            const SizedBox(width: 8),
            TbIconButton(
              icon: Icons.arrow_back,
              tooltip: 'Back (Esc)',
              size: 32,
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 4),
            Text('>_ ',
                style: TextStyle(
                    color: p.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DragToMoveArea(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onDoubleTap: _toggleMaximize,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IgnorePointer(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 300),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: p.foreground,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2),
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle!.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: p.subtle,
                                    fontSize: 9,
                                    letterSpacing: 1.1),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ...actions,
            const SizedBox(width: 6),
            Container(width: 1, height: 22, color: p.border),
            const Padding(
              padding: EdgeInsets.only(left: 10, right: 8),
              child: Center(child: WindowButtons()),
            ),
          ],
        ),
      ),
    );
  }
}

class PageShell extends StatelessWidget {
  const PageShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Scaffold(
      backgroundColor: p.background,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).maybePop(),
        },
        child: Focus(
          autofocus: true,
          child: Column(
            children: [
              TbPageHeader(title: title, subtitle: subtitle, actions: actions),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
                      children: children,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 26, 0, 10),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Text('::',
                style: TextStyle(
                    color: p.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Text(
              text.toUpperCase(),
              style: TextStyle(
                color: p.accentText,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                height: 1,
                color: p.border.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HelpText extends StatelessWidget {
  const HelpText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
        child: Text(
          text,
          style: TextStyle(
              color: context.pal.pageHintText, fontSize: 12.5, height: 1.5),
        ),
      );
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            color: ensureContrast(context.pal.muted, context.pal.background),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      );
}

class ChipRow<T> extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<(String, T)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in options)
          Builder(builder: (context) {
            final on = o.$2 == selected;
            return TbFocusable(
              selected: on,
              radio: true,
              onTap: () => onChanged(o.$2),
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: on ? p.primaryContainer : p.surfaceHigh,
                  border:
                      Border.all(color: on ? p.primary : p.border, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (on) ...[
                      Icon(Icons.check, size: 13, color: p.onPrimaryContainer),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      o.$1.toUpperCase(),
                      maxLines: 1,
                      style: TextStyle(
                        color: on ? p.onPrimaryContainer : p.foreground,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class TbSwitch extends StatelessWidget {
  const TbSwitch({super.key, required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final edge = p.controlEdge;
    return ExcludeSemantics(
      child: Container(
        width: 38,
        height: 20,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: value ? p.primary : Colors.transparent,
          border: Border.all(color: value ? p.primary : edge, width: 1),
        ),
        child: Align(
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 13,
            height: 14,
            color: value ? p.onPrimary : edge,
          ),
        ),
      ),
    );
  }
}

class SliderRow extends StatelessWidget {
  const SliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.suffix = '',
    this.divisions,
    this.decimals = 0,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String suffix;
  final int? divisions;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final shown = '${value.toStringAsFixed(decimals)}$suffix';
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: TextStyle(
                      color: p.bodyText,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: p.surfaceHighest,
                  border: Border.all(color: p.border),
                ),
                child: Text(
                  shown,
                  style: TextStyle(
                    color: p.foreground,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            child: Builder(builder: (ctx) {
              final focused = Focus.of(ctx).hasFocus &&
                  FocusManager.instance.highlightMode ==
                      FocusHighlightMode.traditional;
              return DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                      color: focused ? p.primary : Colors.transparent,
                      width: 2),
                ),
                child: SliderTheme(
                  data: SliderTheme.of(ctx).copyWith(
                    trackHeight: 4,
                    activeTrackColor: p.primary,
                    inactiveTrackColor:
                        mix(p.surfaceHighest, p.foreground, 0.2),
                    thumbColor: p.primary,
                    overlayColor: Colors.transparent,
                    overlayShape: SliderComponentShape.noOverlay,
                    thumbShape: _SquareThumbShape(color: p.primary),
                    trackShape: const RectangularSliderTrackShape(),
                    showValueIndicator: ShowValueIndicator.never,
                  ),
                  child: Slider(
                    value: value.clamp(min, max).toDouble(),
                    min: min,
                    max: max,
                    divisions: divisions,
                    semanticFormatterCallback: (_) => '$label $shown',
                    onChanged: onChanged,
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _SquareThumbShape extends SliderComponentShape {
  const _SquareThumbShape({required this.color});

  final Color color;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(10, 18);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final rect = Rect.fromCenter(center: center, width: 10, height: 18);
    context.canvas.drawRect(rect, Paint()..color = color);
  }
}

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: p.primary.withValues(alpha: 0.10),
        border: Border.all(color: p.primary.withValues(alpha: 0.45)),
      ),
      child: ExcludeSemantics(
          child: Icon(icon,
              color: ensureContrast(p.primary, p.surface, min: 3), size: 17)),
    );
  }
}

class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border.all(color: p.border.withValues(alpha: 0.8), width: 1),
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 58),
                child: SizedBox(
                    height: 1,
                    child: ColoredBox(color: p.border.withValues(alpha: 0.55))),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.fromLTRB(18, 8, 18, 14)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border.all(color: p.border.withValues(alpha: 0.8), width: 1),
      ),
      child: child,
    );
  }
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.below,
    this.toggled,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Widget? below;
  final bool? toggled;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final titleColor =
        danger ? ensureContrast(p.error, p.surface) : p.foreground;
    final head = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          IconTile(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        color: titleColor,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.1)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!,
                        style: TextStyle(
                            color: p.hintText, fontSize: 11, height: 1.4)),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TbFocusable(onTap: onTap, toggled: toggled, inset: 2, child: head),
        if (below != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(58, 0, 16, 14),
            child: below,
          ),
      ],
    );
  }
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SettingsRow(
      icon: icon,
      title: title,
      subtitle: subtitle,
      toggled: value,
      onTap: () => onChanged(!value),
      trailing: TbSwitch(value: value),
    );
  }
}

class KeyCaps extends StatelessWidget {
  const KeyCaps(this.combo, {super.key});

  final String combo;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final keys = combo.split('+');
    return Semantics(
      label: keys.join(' plus '),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < keys.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Container(
                constraints: const BoxConstraints(minWidth: 24),
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.surfaceHighest,
                  border: Border.all(color: p.border, width: 1),
                ),
                child: Text(
                  keys[i].trim(),
                  style: TextStyle(
                    color: p.foreground,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Route<T> tbRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: Motion.d(120),
    reverseTransitionDuration: Motion.d(80),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Motion.curve),
      child: child,
    ),
  );
}

class PickerOption<T> {
  const PickerOption(this.value, this.title, {this.subtitle, this.fontFamily});

  final T value;
  final String title;
  final String? subtitle;
  final String? fontFamily;
}

Future<T?> showOptionPicker<T>(
  BuildContext context, {
  required String title,
  required List<PickerOption<T>> options,
  T? selected,
  bool searchable = false,
  String? footerLabel,
  Future<T?> Function(BuildContext dialogContext)? footerAction,
}) {
  final p = context.pal;
  return showDialog<T>(
    context: context,
    builder: (ctx) => PaletteScope(
      palette: p,
      child: _PickerDialog<T>(
        title: title,
        options: options,
        selected: selected,
        searchable: searchable,
        footerLabel: footerLabel,
        footerAction: footerAction,
      ),
    ),
  );
}

class _PickerDialog<T> extends StatefulWidget {
  const _PickerDialog({
    required this.title,
    required this.options,
    required this.selected,
    required this.searchable,
    this.footerLabel,
    this.footerAction,
  });

  final String title;
  final List<PickerOption<T>> options;
  final T? selected;
  final bool searchable;
  final String? footerLabel;
  final Future<T?> Function(BuildContext)? footerAction;

  @override
  State<_PickerDialog<T>> createState() => _PickerDialogState<T>();
}

class _PickerDialogState<T> extends State<_PickerDialog<T>> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final list = widget.options
        .where((o) =>
            _q.isEmpty ||
            '${o.title} ${o.subtitle ?? ''}'.toLowerCase().contains(_q))
        .toList();
    return Dialog(
      backgroundColor: p.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: p.border.withValues(alpha: 0.9)),
      ),
      clipBehavior: Clip.hardEdge,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 540),
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(context).pop(),
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(widget.title.toUpperCase(),
                            style: TextStyle(
                                color: p.foreground,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.1)),
                      ),
                    ),
                    TbIconButton(
                      icon: Icons.close,
                      tooltip: 'Close (Esc)',
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              if (widget.searchable)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    autofocus: true,
                    style: TextStyle(color: p.foreground, fontSize: 14),
                    onChanged: (v) =>
                        setState(() => _q = v.trim().toLowerCase()),
                    decoration: tbInputDecoration(p,
                        hint: 'Search', icon: Icons.search),
                  ),
                ),
              Flexible(
                child: list.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(28),
                        child: Center(
                          child: Text('Nothing matches “$_q”',
                              style: TextStyle(color: p.hintText)),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                        shrinkWrap: true,
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final o = list[i];
                          final on = o.value == widget.selected;
                          return TbFocusable(
                            selected: on,
                            radio: true,
                            onTap: () => Navigator.of(context).pop(o.value),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 9),
                              decoration: BoxDecoration(
                                color: on
                                    ? p.primaryContainer
                                    : Colors.transparent,
                                border: Border(
                                  left: BorderSide(
                                    color: on ? p.primary : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          o.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: o.fontFamily,
                                            color: on
                                                ? p.onPrimaryContainer
                                                : p.foreground,
                                            fontSize: 12.5,
                                            fontWeight: on
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                        if (o.subtitle != null)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Text(
                                              o.subtitle!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: o.fontFamily,
                                                color: on
                                                    ? p.onPrimaryContainer
                                                    : p.hintText,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (on)
                                    Icon(Icons.check,
                                        size: 16, color: p.onPrimaryContainer),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (widget.footerLabel != null && widget.footerAction != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.edit, size: 16),
                      label: Text(widget.footerLabel!),
                      onPressed: () async {
                        final v = await widget.footerAction!(context);
                        if (context.mounted && v != null) {
                          Navigator.of(context).pop(v);
                        }
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration tbInputDecoration(TbPalette p,
    {String? hint, IconData? icon, Widget? suffix}) {
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: p.hintText, fontSize: 11.5),
    prefixIcon: icon == null ? null : Icon(icon, size: 17, color: p.hintText),
    suffixIcon: suffix,
    isDense: true,
    filled: true,
    fillColor: p.surfaceLowest,
    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
    border: border(p.border, 1),
    enabledBorder: border(p.border, 1),
    focusedBorder: border(p.primary, 2),
  );
}

Future<String?> askText(
  BuildContext context, {
  required String title,
  String? hint,
  String initial = '',
  String confirm = 'OK',
  bool mono = false,
}) {
  final controller = TextEditingController(text: initial);
  final p = context.pal;
  return showDialog<String>(
    context: context,
    builder: (ctx) => PaletteScope(
      palette: p,
      child: AlertDialog(
        backgroundColor: p.surfaceHigh,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: p.border.withValues(alpha: 0.9)),
        ),
        title: Text(title.toUpperCase(),
            style: TextStyle(
                color: p.foreground,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0)),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: controller,
            autofocus: true,
            style: TextStyle(
                color: p.foreground,
                fontSize: 13,
                fontFamily: mono ? 'monospace' : 'monospace'),
            decoration: tbInputDecoration(p, hint: hint),
            onSubmitted: (v) => Navigator.of(ctx).pop(v),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CANCEL')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text),
              child: Text(confirm.toUpperCase())),
        ],
      ),
    ),
  );
}

Future<bool> askConfirm(BuildContext context, String title, String body,
    {String confirm = 'Confirm'}) async {
  final p = context.pal;
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => PaletteScope(
      palette: p,
      child: AlertDialog(
        backgroundColor: p.surfaceHigh,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: p.border.withValues(alpha: 0.9)),
        ),
        title: Text(title.toUpperCase(),
            style: TextStyle(
                color: p.foreground,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0)),
        content: Text(body,
            style: TextStyle(color: p.bodyText, fontSize: 12, height: 1.5)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('CANCEL')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(confirm.toUpperCase())),
        ],
      ),
    ),
  );
  return r ?? false;
}

TbPalette palOf(BuildContext c) => PaletteScope.of(c);
