import 'package:flutter/material.dart';

import '../core/palette.dart';
import '../core/terminal_themes.dart';
import '../services.dart';
import '../terminal/session.dart';
import 'appearance_page.dart';
import 'command_palette.dart';
import 'extra_keys.dart';
import 'quick_commands_page.dart';
import 'settings_page.dart';
import 'tab_strip.dart';
import 'terminal_pane.dart';
import 'themes_page.dart';
import 'widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static Future<void> newTab() async {
    await Services.sessions.create();
  }

  static void openQuick(BuildContext context) => showCommandPalette(context);

  static Future<void> onMenu(BuildContext context, String action) async {
    final manager = Services.sessions;
    switch (action) {
      case 'duplicate':
        final current = manager.active;
        if (current != null) await manager.duplicate(current);
      case 'rename':
        final target = manager.active;
        if (target == null) return;
        final name = await askText(context,
            title: 'Rename tab', initial: target.title, hint: 'Tab name');
        if (name != null) target.rename(name);
      case 'themes':
        await Navigator.of(context).push(tbRoute(const ThemesPage()));
      case 'appearance':
        await Navigator.of(context).push(tbRoute(const AppearancePage()));
      case 'quick-edit':
        await Navigator.of(context).push(tbRoute(const QuickCommandsPage()));
      case 'settings':
        await Navigator.of(context).push(tbRoute(const SettingsPage()));
      case 'about':
        await _about(context);
    }
    manager.active?.focusNode.requestFocus();
  }

  static Future<void> _about(BuildContext context) {
    final d = Services.distro;
    final p = context.pal;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 130,
                child: Text(k.toUpperCase(),
                    style: TextStyle(
                        color: p.subtle, fontSize: 10.5, letterSpacing: 0.6)),
              ),
              Expanded(
                child: Text(v.isEmpty ? '—' : v,
                    style: TextStyle(
                        color: p.foreground,
                        fontSize: 12.5,
                        fontFamily: 'monospace')),
              ),
            ],
          ),
        );
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surfaceHigh,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: p.border),
        ),
        titlePadding: const EdgeInsets.fromLTRB(22, 18, 22, 6),
        contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
        title: Row(
          children: [
            Text('>_ ',
                style: TextStyle(
                    color: p.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700)),
            Text('THIS SYSTEM',
                style: TextStyle(
                    color: p.foreground,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2)),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Divider(color: p.border),
              const SizedBox(height: 8),
              row('Distribution', '${d.name} ${d.version}'),
              row('Based on', d.idLike),
              row('Package manager', d.pkg.name),
              row('Kernel', '${d.kernel} ${d.arch}'),
              row('Init', d.init),
              row('Desktop', d.desktop),
              row('Privileges', d.isRoot ? 'root' : d.priv.trim()),
              row('Flatpak / Snap',
                  '${d.hasFlatpak ? 'yes' : 'no'} / ${d.hasSnap ? 'yes' : 'no'}'),
              if (d.aurHelper.isNotEmpty) row('AUR helper', d.aurHelper),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('CLOSE'))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final manager = Services.sessions;
    final settings = Services.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final theme = TbTerminalTheme.byId(settings.themeId);
        final palette = TbPalette.fromTerminal(theme);
        return PaletteScope(
          palette: palette,
          child: Builder(
            builder: (context) => Scaffold(
              backgroundColor: palette.background,
              body: SafeArea(
                child: Column(
                  children: [
                    TabStrip(
                      onNewTab: newTab,
                      onQuickCommands: () => openQuick(context),
                    ),
                    Expanded(
                      child: ListenableBuilder(
                        listenable: manager,
                        builder: (context, _) {
                          final active = manager.active;
                          if (active == null) return const SizedBox.shrink();
                          return TerminalPane(
                            key: ValueKey(active.id),
                            session: active,
                            active: true,
                            onQuickCommands: () => openQuick(context),
                            onNewTab: newTab,
                          );
                        },
                      ),
                    ),
                    ListenableBuilder(
                      listenable: Listenable.merge([manager, settings]),
                      builder: (context, _) {
                        final s = manager.active;
                        if (s == null || !settings.extraKeys) {
                          return const SizedBox.shrink();
                        }
                        return ExtraKeysBar(session: s);
                      },
                    ),
                    ListenableBuilder(
                      listenable: manager,
                      builder: (context, _) {
                        final s = manager.active;
                        if (s == null) return const SizedBox.shrink();
                        return _StatusBar(session: s);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.session});

  final TerbianSession session;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final manager = Services.sessions;
    return ListenableBuilder(
      listenable: Listenable.merge([session, Services.settings, manager]),
      builder: (context, _) {
        final location =
            session.cwd == null || session.cwd!.isEmpty ? '~' : session.cwd!;
        final state = session.exited ? 'EXIT' : 'READY';
        final number = (manager.activeIndex + 1).toString().padLeft(2, '0');
        return Container(
          height: 24,
          decoration: BoxDecoration(
            color: p.surfaceLowest,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Row(
            children: [
              Container(
                width: 78,
                color: session.exited ? p.error : p.primary,
                alignment: Alignment.center,
                child: Text(
                  '■ $state',
                  style: TextStyle(
                    color: session.exited
                        ? (p.dark ? Colors.black : Colors.white)
                        : p.onPrimary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('cwd',
                  style: TextStyle(
                      color: p.subtle, fontSize: 9, letterSpacing: 0.8)),
              const SizedBox(width: 6),
              Expanded(
                child: Tooltip(
                  message: location,
                  waitDuration: const Duration(milliseconds: 600),
                  child: Text(
                    location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.muted, fontSize: 10.5),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _Sep(color: p.border),
              const SizedBox(width: 10),
              Text('sh',
                  style: TextStyle(
                      color: p.subtle, fontSize: 9, letterSpacing: 0.8)),
              const SizedBox(width: 6),
              Text(session.shellName,
                  style: TextStyle(color: p.muted, fontSize: 10.5)),
              const SizedBox(width: 12),
              _Sep(color: p.border),
              const SizedBox(width: 10),
              Text(number,
                  style: TextStyle(
                      color: p.primary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 170),
                child: Text(
                  session.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.muted, fontSize: 10.5),
                ),
              ),
              const SizedBox(width: 12),
              _Sep(color: p.border),
              const SizedBox(width: 10),
              Text('${manager.sessions.length} tabs',
                  style: TextStyle(color: p.subtle, fontSize: 10)),
              const SizedBox(width: 10),
            ],
          ),
        );
      },
    );
  }
}

class _Sep extends StatelessWidget {
  const _Sep({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 12, color: color);
}
