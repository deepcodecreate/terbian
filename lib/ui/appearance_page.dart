import 'package:flutter/material.dart';

import '../core/settings.dart';
import '../services.dart';
import 'widgets.dart';

const _seeds = <int>[
  0xFFD70A53,
  0xFFE53935,
  0xFFF4511E,
  0xFFFFB300,
  0xFF7CB342,
  0xFF00897B,
  0xFF039BE5,
  0xFF3949AB,
  0xFF8E24AA,
  0xFFEC407A,
  0xFF6D4C41,
  0xFF546E7A,
];

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Services.settings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final p = context.pal;
        final fromSeed = s.colorSource != ColorSource.terminal;
        final accent = Services.accent.value;
        return PageShell(
          title: 'App appearance',
          subtitle: 'Colors and contrast',
          children: [
            Container(
              height: 118,
              margin: const EdgeInsets.only(top: 12),
              decoration: BoxDecoration(
                color: p.surfaceLowest,
                border: Border.all(color: p.border),
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('>_ ',
                          style: TextStyle(
                              color: p.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700)),
                      Text('TERBIAN PREVIEW',
                          style: TextStyle(
                              color: p.subtle,
                              fontSize: 9.5,
                              letterSpacing: 1.6)),
                      const Spacer(),
                      Text('tty1',
                          style: TextStyle(color: p.subtle, fontSize: 9.5)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(r'user@terbian:~$ echo $TERM',
                      style: TextStyle(
                          color: p.muted,
                          fontSize: 11.5,
                          fontFamily: 'monospace')),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Text('xterm-256color',
                          style: TextStyle(
                              color: p.foreground,
                              fontSize: 11.5,
                              fontFamily: 'monospace')),
                      const SizedBox(width: 5),
                      Container(width: 7, height: 13, color: p.primary),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      for (var i = 0; i < 6; i++)
                        Container(
                          width: 22,
                          height: 7,
                          margin: const EdgeInsets.only(right: 4),
                          color: i == 0 ? p.foreground : p.border,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SectionTitle('Theme'),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Light or dark'),
                  ChipRow<AppThemeMode>(
                    options: const [
                      ('System', AppThemeMode.system),
                      ('Light', AppThemeMode.light),
                      ('Dark', AppThemeMode.dark),
                    ],
                    selected: s.themeMode,
                    onChanged: (v) => s.themeMode = v,
                  ),
                  const FieldLabel('Where colors come from'),
                  ChipRow<ColorSource>(
                    options: const [
                      ('Terminal', ColorSource.terminal),
                      ('System accent', ColorSource.system),
                      ('Seed color', ColorSource.seed),
                    ],
                    selected: s.colorSource,
                    onChanged: (v) {
                      s.colorSource = v;
                      if (v == ColorSource.system) Services.refreshAccent();
                    },
                  ),
                  if (s.colorSource == ColorSource.system)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        accent == null
                            ? 'No system accent was found on this desktop. The seed color is used instead.'
                            : 'Follows the accent color of your GNOME or KDE desktop.',
                        style: TextStyle(color: p.hintText, fontSize: 12),
                      ),
                    ),
                  if (fromSeed) ...[
                    const FieldLabel('Seed color'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in _seeds)
                          _SeedBox(
                            color: Color(c),
                            selected: s.seed.toARGB32() == c,
                            onTap: () {
                              s.seed = Color(c);
                              if (s.colorSource == ColorSource.system) {
                                s.colorSource = ColorSource.seed;
                              }
                            },
                          ),
                        ChipRow<int>(
                          options: const [('Custom hex…', 0)],
                          selected: -1,
                          onChanged: (_) async {
                            final v = await askText(context,
                                title: 'Seed color',
                                hint: '#D70A53',
                                mono: true);
                            final parsed = _parseHex(v);
                            if (parsed != null) s.seed = parsed;
                          },
                        ),
                      ],
                    ),
                    const FieldLabel('Palette style'),
                    ChipRow<PaletteStyle>(
                      options: const [
                        ('Tonal spot', PaletteStyle.tonalSpot),
                        ('Vibrant', PaletteStyle.vibrant),
                        ('Expressive', PaletteStyle.expressive),
                        ('Neutral', PaletteStyle.neutral),
                        ('Monochrome', PaletteStyle.monochrome),
                      ],
                      selected: s.paletteStyle,
                      onChanged: (v) => s.paletteStyle = v,
                    ),
                  ],
                  const FieldLabel('Contrast'),
                  ChipRow<int>(
                    options: const [
                      ('Standard', 0),
                      ('Medium', 1),
                      ('High', 2)
                    ],
                    selected: s.contrast,
                    onChanged: (v) => s.contrast = v,
                  ),
                ],
              ),
            ),
            if (fromSeed) ...[
              const SizedBox(height: 14),
              SettingsCard(children: [
                SwitchRow(
                  icon: Icons.contrast_outlined,
                  title: 'Pure black',
                  subtitle:
                      'Deepest background in dark mode, easy on OLED screens',
                  value: s.pureBlack,
                  onChanged: (v) => s.pureBlack = v,
                ),
              ]),
            ],
            const SectionTitle('Interface'),
            Panel(
              child: Column(
                children: [
                  SliderRow(
                    label: 'Interface text size',
                    value: s.textScale * 100,
                    min: 85,
                    max: 130,
                    suffix: '%',
                    onChanged: (v) => s.textScale = v.round() / 100,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static Color? _parseHex(String? raw) {
    if (raw == null) return null;
    var h = raw.trim().replaceAll('#', '');
    if (h.length == 3) h = h.split('').map((c) => '$c$c').join();
    if (h.length != 6) return null;
    final v = int.tryParse(h, radix: 16);
    return v == null ? null : Color(0xFF000000 | v);
  }
}

class _SeedBox extends StatefulWidget {
  const _SeedBox({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SeedBox> createState() => _SeedBoxState();
}

class _SeedBoxState extends State<_SeedBox> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final border =
        widget.selected ? p.foreground : (_hover ? p.muted : p.border);
    final check =
        ThemeData.estimateBrightnessForColor(widget.color) == Brightness.dark
            ? Colors.white
            : Colors.black;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: 34,
          height: 34,
          padding: const EdgeInsets.all(3),
          decoration:
              BoxDecoration(border: Border.all(color: border, width: 2)),
          child: ColoredBox(
            color: widget.color,
            child: widget.selected
                ? Icon(Icons.check, size: 15, color: check)
                : null,
          ),
        ),
      ),
    );
  }
}
