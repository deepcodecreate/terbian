import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'core/distro.dart';
import 'core/native.dart';
import 'core/settings.dart';
import 'services.dart';
import 'shortcuts.dart';
import 'terminal/session_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.instance.load();

  await windowManager.ensureInitialized();
  const options = WindowOptions(
    size: Size(1120, 720),
    minimumSize: Size(620, 400),
    center: true,
    title: 'Terbian',
    titleBarStyle: TitleBarStyle.hidden,
    backgroundColor: Color(0xFF0A0B0C),
  );
  windowManager.waitUntilReadyToShow(options, () async {
    try {
      final bundle = File(Platform.resolvedExecutable).parent.path;
      final icon =
          File('$bundle/data/flutter_assets/assets/icon/terbian_icon.png');
      if (await icon.exists()) {
        await windowManager.setIcon(icon.path);
      }
    } catch (_) {}
    await windowManager.show();
    await windowManager.focus();
  });

  try {
    TerbianCore.instance;
  } catch (e) {
    runApp(_FatalApp('$e'));
    return;
  }

  Services.distro = DistroInfo.detect();
  Services.sessions = SessionManager(AppSettings.instance, Services.distro);
  Services.refreshAccent();

  runApp(const TerbianApp());
  AppShortcuts.install();
  await Services.sessions.create();
}

class _FatalApp extends StatelessWidget {
  const _FatalApp(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: const Color(0xFF0A0B0C),
      textTheme: ThemeData.dark(useMaterial3: true).textTheme.apply(
            fontFamily: 'monospace',
          ),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('>_',
                    style: TextStyle(
                        color: Color(0xFF54E08A),
                        fontSize: 32,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                const Text('TERBIAN COULD NOT START',
                    style: TextStyle(
                        fontSize: 13,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
