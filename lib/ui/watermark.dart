import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/settings.dart';

class Emblems {
  static const auto = 'auto';
  static const none = 'none';

  static const ids = [
    'none',
    'auto',
    'kali',
    'ubuntu',
    'debian',
    'arch',
    'blackarch',
    'freebsd',
    'pacman',
    'redhat',
  ];

  static String label(String id) => switch (id) {
        'none' => 'None',
        'auto' => 'This distro',
        'kali' => 'Kali',
        'ubuntu' => 'Ubuntu',
        'debian' => 'Debian',
        'arch' => 'Arch',
        'blackarch' => 'BlackArch',
        'freebsd' => 'FreeBSD',
        'pacman' => 'Pacman',
        'redhat' => 'Red Hat',
        _ => id,
      };

  static String asset(String id) => 'assets/emblems/$id.svg';
}

class WatermarkConfig {
  const WatermarkConfig({
    required this.emblem,
    required this.style,
    required this.position,
    required this.strength,
    required this.size,
  });

  final String emblem;
  final WmStyle style;
  final WmPosition position;
  final int strength;
  final int size;

  factory WatermarkConfig.fromSettings(AppSettings s) => WatermarkConfig(
        emblem: s.wmEmblem,
        style: s.wmStyle,
        position: s.wmPosition,
        strength: s.wmStrength,
        size: s.wmSize,
      );

  WatermarkConfig copyWith({String? emblem, WmPosition? position}) =>
      WatermarkConfig(
        emblem: emblem ?? this.emblem,
        style: style,
        position: position ?? this.position,
        strength: strength,
        size: size,
      );
}

class WatermarkLayer extends StatelessWidget {
  const WatermarkLayer({
    super.key,
    required this.config,
    required this.foreground,
    required this.accent,
    required this.autoEmblem,
    this.inset = 18,
  });

  final WatermarkConfig config;
  final Color foreground;
  final Color accent;
  final String autoEmblem;
  final double inset;

  @override
  Widget build(BuildContext context) {
    var id = config.emblem;
    if (id == Emblems.auto) id = autoEmblem;
    if (id == Emblems.none || id.isEmpty) return const SizedBox.shrink();

    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        final side = (box.biggest.shortestSide.isFinite
                ? box.biggest.shortestSide
                : 200) *
            config.size /
            100;
        final strength = config.strength.clamp(5, 60) / 100;
        final center = config.position == WmPosition.center;

        Widget glyph(Color color, double alpha,
            {double dx = 0, double dy = 0, double grow = 0}) {
          final s = side + grow * 2;
          return Transform.translate(
            offset: Offset(dx - grow, dy - grow),
            child: Opacity(
              opacity: alpha.clamp(0.0, 1.0),
              child: SvgPicture.asset(
                Emblems.asset(id),
                width: s,
                height: s,
                colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
              ),
            ),
          );
        }

        final layers = <Widget>[];
        switch (config.style) {
          case WmStyle.emboss:
            final off = (side / 70).clamp(1.0, 6.0);
            layers
                .add(glyph(Colors.white, strength * 0.55, dx: -off, dy: -off));
            layers.add(glyph(Colors.black, strength * 1.6, dx: off, dy: off));
            layers.add(glyph(foreground, strength * 0.45));
          case WmStyle.glow:
            for (var i = 3; i >= 1; i--) {
              layers
                  .add(glyph(accent, strength * 0.22, grow: side * 0.035 * i));
            }
            layers.add(glyph(accent, strength * 0.85));
          case WmStyle.faint:
            layers.add(glyph(foreground, strength));
        }

        final stack = SizedBox(
          width: side,
          height: side,
          child: Stack(clipBehavior: Clip.none, children: [
            for (final l in layers)
              Positioned.fill(
                  child: OverflowBox(
                maxWidth: double.infinity,
                maxHeight: double.infinity,
                alignment: Alignment.topLeft,
                child: l,
              ))
          ]),
        );

        return Align(
          alignment: center ? Alignment.center : Alignment.bottomRight,
          child: Padding(
            padding: EdgeInsets.all(center ? 0 : inset),
            child: stack,
          ),
        );
      }),
    );
  }
}
