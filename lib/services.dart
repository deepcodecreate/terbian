import 'package:flutter/material.dart';

import 'core/distro.dart';
import 'core/palette.dart';
import 'core/settings.dart';
import 'terminal/session_manager.dart';

class Services {
  static late DistroInfo distro;
  static late SessionManager sessions;
  static final navigatorKey = GlobalKey<NavigatorState>();
  static final ValueNotifier<Color?> accent = ValueNotifier(null);

  static AppSettings get settings => AppSettings.instance;

  static Future<void> refreshAccent() async {
    accent.value = await SystemAccent.read(force: true);
  }
}

class PaletteScope extends InheritedWidget {
  const PaletteScope({super.key, required this.palette, required super.child});

  final TbPalette palette;

  static TbPalette of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PaletteScope>()!.palette;

  @override
  bool updateShouldNotify(PaletteScope old) => old.palette != palette;
}

extension PaletteContext on BuildContext {
  TbPalette get pal => PaletteScope.of(this);
}
