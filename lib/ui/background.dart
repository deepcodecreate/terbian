import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/settings.dart';

class BackgroundLayer extends StatelessWidget {
  const BackgroundLayer(
      {super.key, required this.settings, required this.color});

  final AppSettings settings;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final path = settings.bgImage;
    final file = path.isEmpty ? null : File(path);

    if (file == null || !file.existsSync()) {
      return ColoredBox(color: color, child: const SizedBox.expand());
    }

    final fit = settings.bgFit;
    Widget image = Image.file(
      file,
      fit: switch (fit) {
        BgFit.cover => BoxFit.cover,
        BgFit.contain => BoxFit.contain,
        BgFit.stretch => BoxFit.fill,
        BgFit.tile => BoxFit.none,
      },
      repeat: fit == BgFit.tile ? ImageRepeat.repeat : ImageRepeat.noRepeat,
      alignment: Alignment.center,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => const SizedBox.expand(),
    );

    final blur = settings.bgBlur;
    if (blur > 0) {
      image = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: blur.toDouble(),
          sigmaY: blur.toDouble(),
          tileMode: TileMode.clamp,
        ),
        child: image,
      );
    }

    final dim = settings.bgDim / 100;
    final layer = settings.terminalOpacity / 100;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: color, child: const SizedBox.expand()),
        Opacity(opacity: settings.bgOpacity / 100, child: image),
        if (dim > 0) ColoredBox(color: Colors.black.withValues(alpha: dim)),
        if (layer > 0) ColoredBox(color: color.withValues(alpha: layer)),
      ],
    );
  }
}
