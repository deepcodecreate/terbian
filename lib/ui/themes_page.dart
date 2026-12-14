import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/prompt_style.dart';
import '../core/settings.dart';
import '../core/terminal_themes.dart';
import '../services.dart';
import 'watermark.dart';
import 'widgets.dart';

const _monoFallback = [
  'DejaVu Sans Mono',
  'Noto Sans Mono',
  'Liberation Mono',
  'Symbols Nerd Font Mono',
  'monospace'
];

class ThemesPage extends StatelessWidget {
  const ThemesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Services.settings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final p = context.pal;
        final current = TbTerminalTheme.byId(s.themeId);
        final hasEmblem = s.wmEmblem != 'none';
        final hasImage = s.bgImage.isNotEmpty;
        return PageShell(
          title: 'Terminal colors and background',
          subtitle: 'Themes, prompt, emblem and picture',
          children: [
            const SectionTitle('Color themes'),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final t in TbTerminalTheme.all)
                  _ThemeCard(
                      theme: t,
                      selected: t.id == current.id,
                      onTap: () => s.themeId = t.id),
              ],
            ),
            const SectionTitle('Prompt style'),
            const HelpText(
                'How the command line looks. Works with bash, zsh and fish. The tab you are in '
                'changes right away when its shell is waiting for input; other shells keep their own prompt.'),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final ps in PromptStyle.all)
                  _PromptCard(
                    style: ps,
                    theme: current,
                    selected: ps.id == s.promptId,
                    onTap: () {
                      s.promptId = ps.id;
                      PromptStyle.writeRcFile(ps);
                      Services.sessions.active?.applyPromptNow();
                    },
                  ),
              ],
            ),
            const SectionTitle('Background emblem'),
            const HelpText(
                'A faint emblem behind the terminal text. “This distro” follows the system you are on.'),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final id in Emblems.ids)
                  _EmblemTile(
                      id: id,
                      selected: s.wmEmblem == id,
                      theme: current,
                      onTap: () => s.wmEmblem = id),
              ],
            ),
            if (hasEmblem) ...[
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Style'),
                    ChipRow<WmStyle>(
                      options: const [
                        ('Faint', WmStyle.faint),
                        ('Embossed', WmStyle.emboss),
                        ('Glow', WmStyle.glow)
                      ],
                      selected: s.wmStyle,
                      onChanged: (v) => s.wmStyle = v,
                    ),
                    const FieldLabel('Position'),
                    ChipRow<WmPosition>(
                      options: const [
                        ('Center', WmPosition.center),
                        ('Corner', WmPosition.corner)
                      ],
                      selected: s.wmPosition,
                      onChanged: (v) => s.wmPosition = v,
                    ),
                    const SizedBox(height: 6),
                    SliderRow(
                      label: 'Visibility',
                      value: s.wmStrength.toDouble(),
                      min: 5,
                      max: 60,
                      onChanged: (v) => s.wmStrength = v.round(),
                    ),
                    SliderRow(
                      label: 'Size',
                      value: s.wmSize.toDouble(),
                      min: 30,
                      max: 100,
                      suffix: '%',
                      onChanged: (v) => s.wmSize = v.round(),
                    ),
                  ],
                ),
              ),
            ],
            const SectionTitle('Background picture'),
            const HelpText(
                'Show your own picture behind the terminal. PNG, JPG, WebP, GIF and BMP work.'),
            Panel(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  ClipRect(
                    child: SizedBox(
                      width: 104,
                      height: 68,
                      child: hasImage && File(s.bgImage).existsSync()
                          ? Image.file(File(s.bgImage),
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.high)
                          : ColoredBox(
                              color: p.surfaceHighest,
                              child:
                                  Icon(Icons.image_outlined, color: p.hintText),
                            ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      hasImage
                          ? s.bgImage.split('/').last
                          : 'No picture selected',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: p.foreground,
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () async {
                      final r = await FilePicker.platform
                          .pickFiles(type: FileType.image);
                      final path = r?.files.single.path;
                      if (path != null) s.bgImage = path;
                    },
                    child: Text(hasImage ? 'Change' : 'Choose'),
                  ),
                  if (hasImage) ...[
                    const SizedBox(width: 4),
                    TbIconButton(
                      icon: Icons.delete_outline,
                      tooltip: 'Remove picture',
                      onTap: () => s.bgImage = '',
                    ),
                  ],
                ],
              ),
            ),
            if (hasImage) ...[
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Fit'),
                    ChipRow<BgFit>(
                      options: const [
                        ('Cover', BgFit.cover),
                        ('Contain', BgFit.contain),
                        ('Stretch', BgFit.stretch),
                        ('Tile', BgFit.tile),
                      ],
                      selected: s.bgFit,
                      onChanged: (v) => s.bgFit = v,
                    ),
                    const SizedBox(height: 6),
                    SliderRow(
                      label: 'Picture opacity',
                      value: s.bgOpacity.toDouble(),
                      min: 0,
                      max: 100,
                      suffix: '%',
                      onChanged: (v) => s.bgOpacity = v.round(),
                    ),
                    SliderRow(
                      label: 'Blur',
                      value: s.bgBlur.toDouble(),
                      min: 0,
                      max: 40,
                      onChanged: (v) => s.bgBlur = v.round(),
                    ),
                    SliderRow(
                      label: 'Darken',
                      value: s.bgDim.toDouble(),
                      min: 0,
                      max: 90,
                      suffix: '%',
                      onChanged: (v) => s.bgDim = v.round(),
                    ),
                    SliderRow(
                      label: 'Terminal color layer',
                      value: s.terminalOpacity.toDouble(),
                      min: 0,
                      max: 100,
                      suffix: '%',
                      onChanged: (v) => s.terminalOpacity = v.round(),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Lower the color layer to let more of the picture through behind the text.',
                        style: TextStyle(color: p.hintText, fontSize: 12.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.selected,
    required this.onTap,
    required this.background,
    required this.child,
    this.width,
    this.height,
    this.padding = const EdgeInsets.all(12),
  });

  final bool selected;
  final VoidCallback onTap;
  final Color background;
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return TbFocusable(
      selected: selected,
      radio: true,
      onTap: onTap,
      child: Container(
        width: width,
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: selected ? p.primary : p.border, width: 2),
        ),
        child: child,
      ),
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip(this.colors);

  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 8,
      width: double.infinity,
      child: CustomPaint(painter: _StripPainter(colors)),
    );
  }
}

class _StripPainter extends CustomPainter {
  _StripPainter(this.colors);

  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final n = colors.length;
    for (var i = 0; i < n; i++) {
      final l = (size.width * i / n).roundToDouble();
      final r = i == n - 1
          ? size.width.roundToDouble()
          : (size.width * (i + 1) / n).roundToDouble();
      canvas.drawRect(
          Rect.fromLTRB(l, 0, r, size.height),
          Paint()
            ..color = colors[i]
            ..isAntiAlias = false);
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) => old.colors != colors;
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard(
      {required this.theme, required this.selected, required this.onTap});

  final TbTerminalTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const mono = TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: _monoFallback,
        fontSize: 11.5,
        height: 1.35);
    return _Choice(
      selected: selected,
      onTap: onTap,
      background: theme.background,
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(theme.name.toUpperCase(),
                    style: TextStyle(
                        color: theme.foreground,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8)),
              ),
              if (selected)
                Container(
                  width: 14,
                  height: 14,
                  color: theme.cursor,
                  alignment: Alignment.center,
                  child: Icon(Icons.check,
                      size: 10,
                      color:
                          ThemeData.estimateBrightnessForColor(theme.cursor) ==
                                  Brightness.dark
                              ? Colors.white
                              : Colors.black),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(style: mono.copyWith(color: theme.foreground), children: [
              TextSpan(
                  text: 'user@host',
                  style: TextStyle(color: theme.standard[2])),
              const TextSpan(text: ':'),
              TextSpan(
                  text: '~/src', style: TextStyle(color: theme.standard[4])),
              const TextSpan(text: r'$ ls'),
              const TextSpan(text: '\n'),
              TextSpan(text: 'docs ', style: TextStyle(color: theme.bright[4])),
              TextSpan(
                  text: 'run.sh ', style: TextStyle(color: theme.bright[2])),
              TextSpan(
                  text: 'error', style: TextStyle(color: theme.standard[1])),
            ]),
          ),
          const SizedBox(height: 10),
          _Strip([for (var i = 0; i < 8; i++) theme.standard[i]]),
          _Strip([for (var i = 0; i < 8; i++) theme.bright[i]]),
        ],
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.style,
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final PromptStyle style;
  final TbTerminalTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: _monoFallback,
        fontSize: 12,
        height: 1.3,
        color: theme.foreground);
    final blue = theme.standard[4];
    Widget sample() {
      switch (style.id) {
        case 'kali':
          return Text.rich(TextSpan(style: m, children: [
            TextSpan(text: '┌──(', style: TextStyle(color: blue)),
            TextSpan(
                text: 'user@host',
                style: TextStyle(
                    color: theme.bright[4], fontWeight: FontWeight.bold)),
            TextSpan(text: ')-[', style: TextStyle(color: blue)),
            const TextSpan(text: '~/src'),
            TextSpan(text: ']\n└─', style: TextStyle(color: blue)),
            TextSpan(
                text: r'$ ',
                style: TextStyle(
                    color: theme.bright[4], fontWeight: FontWeight.bold)),
          ]));
        case 'rounded':
          return Text.rich(TextSpan(style: m, children: [
            TextSpan(text: '╭─', style: TextStyle(color: theme.standard[5])),
            TextSpan(
                text: 'user',
                style: TextStyle(
                    color: theme.bright[6], fontWeight: FontWeight.bold)),
            TextSpan(text: '@', style: TextStyle(color: theme.bright[0])),
            TextSpan(
                text: 'host ',
                style: TextStyle(
                    color: theme.bright[2], fontWeight: FontWeight.bold)),
            TextSpan(
                text: '~/src\n', style: TextStyle(color: theme.standard[3])),
            TextSpan(
                text: '╰─❯ ',
                style: TextStyle(
                    color: theme.bright[5], fontWeight: FontWeight.bold)),
          ]));
        case 'arrow':
          return Text.rich(TextSpan(style: m, children: [
            TextSpan(
                text: '➜ ',
                style: TextStyle(
                    color: theme.bright[2], fontWeight: FontWeight.bold)),
            TextSpan(
                text: '~/src ',
                style: TextStyle(
                    color: theme.bright[6], fontWeight: FontWeight.bold)),
          ]));
        default:
          return Text('Your shell’s own prompt',
              style:
                  m.copyWith(color: theme.foreground.withValues(alpha: 0.75)));
      }
    }

    return _Choice(
      selected: selected,
      onTap: onTap,
      background: theme.background,
      width: 220,
      height: 100,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(style.label.toUpperCase(),
              style: TextStyle(
                  color: theme.foreground,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8)),
          const SizedBox(height: 8),
          sample(),
        ],
      ),
    );
  }
}

class _EmblemTile extends StatelessWidget {
  const _EmblemTile(
      {required this.id,
      required this.selected,
      required this.theme,
      required this.onTap});

  final String id;
  final bool selected;
  final TbTerminalTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Services.settings;
    final shown = id == 'auto' ? Services.distro.emblemId : id;
    return _Choice(
      selected: selected,
      onTap: onTap,
      background: theme.background,
      width: 96,
      height: 96,
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          if (shown != 'none')
            Positioned.fill(
              child: WatermarkLayer(
                config: WatermarkConfig(
                  emblem: shown,
                  style: s.wmStyle,
                  position: WmPosition.center,
                  strength: s.wmStrength < 30 ? 40 : s.wmStrength,
                  size: 70,
                ),
                foreground: theme.foreground,
                accent: theme.cursor,
                autoEmblem: Services.distro.emblemId,
              ),
            ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(Emblems.label(id),
                  style: TextStyle(
                      color: theme.foreground,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}
