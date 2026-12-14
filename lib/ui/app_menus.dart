import 'package:flutter/material.dart';

import '../services.dart';
import '../terminal/session.dart';
import 'home_page.dart';
import 'tb_menu.dart';
import 'widgets.dart';

class AppMenus {
  static List<MenuEntry> _look(BuildContext context) => [
        const MenuHeader('Look'),
        const MenuCustom(_swatches),
        MenuAction(
          icon: Icons.palette,
          label: 'Themes and background…',
          onTap: () => HomePage.onMenu(context, 'themes'),
        ),
        MenuAction(
          icon: Icons.auto_awesome,
          label: 'App appearance…',
          onTap: () => HomePage.onMenu(context, 'appearance'),
        ),
        MenuAction(
          icon: Icons.keyboard_alt,
          label: 'Extra keys bar',
          checked: Services.settings.extraKeys,
          onTap: () =>
              Services.settings.extraKeys = !Services.settings.extraKeys,
        ),
      ];

  static Widget _swatches(BuildContext context) => const ThemeSwatches();
  static Widget _fontRow(BuildContext context) => const FontSizeRow();

  static List<MenuEntry> _app(BuildContext context) => [
        const MenuHeader('Terbian'),
        MenuAction(
          icon: Icons.bolt,
          label: 'My quick commands…',
          onTap: () => HomePage.onMenu(context, 'quick-edit'),
        ),
        MenuAction(
          icon: Icons.settings,
          label: 'Settings',
          shortcut: 'Ctrl+,',
          onTap: () => HomePage.onMenu(context, 'settings'),
        ),
        MenuAction(
          icon: Icons.info_outline,
          label: 'About this system',
          onTap: () => HomePage.onMenu(context, 'about'),
        ),
      ];

  static List<MenuEntry> _tabActions(BuildContext context, TerbianSession s,
      {bool withNew = true}) {
    final m = Services.sessions;
    final i = m.sessions.indexOf(s);
    final n = m.sessions.length;
    return [
      if (withNew)
        MenuAction(
          icon: Icons.add,
          label: 'New tab',
          shortcut: 'Ctrl+Shift+T',
          onTap: HomePage.newTab,
        ),
      MenuAction(
        icon: Icons.copy_all,
        label: 'Duplicate tab',
        shortcut: 'Ctrl+Shift+D',
        onTap: () => m.duplicate(s),
      ),
      MenuAction(
        icon: Icons.edit,
        label: 'Rename…',
        onTap: () async {
          final name = await askText(context,
              title: 'Rename tab', initial: s.title, hint: 'Tab name');
          if (name != null) s.rename(name);
        },
      ),
      MenuAction(
        icon: Icons.west,
        label: 'Move left',
        enabled: i > 0,
        onTap: () => m.move(i, i - 1),
      ),
      MenuAction(
        icon: Icons.east,
        label: 'Move right',
        enabled: i >= 0 && i < n - 1,
        onTap: () => m.move(i, i + 2),
      ),
      const MenuDivider(),
      MenuAction(
        icon: Icons.close,
        label: 'Close tab',
        shortcut: 'Ctrl+Shift+W',
        onTap: () => m.close(s),
      ),
      MenuAction(
        icon: Icons.keyboard_tab,
        label: 'Close tabs to the right',
        enabled: i >= 0 && i < n - 1,
        onTap: () => m.closeToRight(s),
      ),
      MenuAction(
        icon: Icons.tab_unselected,
        label: 'Close other tabs',
        enabled: n > 1,
        onTap: () => m.closeOthers(s),
      ),
      MenuAction(
        icon: Icons.clear_all,
        label: 'Close all tabs',
        danger: true,
        onTap: () => m.closeAll(),
      ),
    ];
  }

  static Future<void> terminal(
    BuildContext context,
    TerbianSession s,
    Offset at, {
    required VoidCallback onQuickCommands,
    required VoidCallback onNewTab,
  }) async {
    await showTbMenu(context, at, [
      MenuIconRow([
        MenuAction(
          icon: Icons.content_copy,
          label: 'Copy',
          shortcut: 'Ctrl+Shift+C',
          enabled: s.hasSelection,
          onTap: () => s.copySelection(),
        ),
        MenuAction(
          icon: Icons.content_paste,
          label: 'Paste',
          shortcut: 'Ctrl+Shift+V',
          onTap: () => s.pasteClipboard(),
        ),
        MenuAction(
          icon: Icons.cleaning_services,
          label: 'Clear',
          onTap: s.clearScreen,
        ),
        MenuAction(
          icon: Icons.add_box,
          label: 'New tab',
          shortcut: 'Ctrl+Shift+T',
          onTap: onNewTab,
        ),
      ]),
      const MenuDivider(),
      MenuAction(
        icon: Icons.bolt,
        label: 'Quick commands…',
        shortcut: 'Ctrl+Shift+P',
        onTap: onQuickCommands,
      ),
      MenuAction(
        icon: Icons.restart_alt,
        label: 'Reset terminal',
        onTap: s.resetTerminal,
      ),
      const MenuCustom(_fontRow),
      const MenuDivider(),
      MenuAction(
        icon: Icons.tab,
        label: 'This tab',
        children: _tabActions(context, s, withNew: false),
      ),
      MenuAction(
        icon: Icons.palette_outlined,
        label: 'Look and theme',
        children: _look(context),
      ),
      const MenuDivider(),
      ..._app(context).skip(1),
    ]);
    s.focusNode.requestFocus();
  }

  static Future<void> tab(BuildContext context, TerbianSession s, Offset at) {
    return showTbMenu(context, at, [
      MenuHeader(s.title),
      ..._tabActions(context, s),
    ]);
  }

  static Future<void> bar(BuildContext context, Offset at) {
    final active = Services.sessions.active;
    return showTbMenu(context, at, [
      MenuAction(
        icon: Icons.add,
        label: 'New tab',
        shortcut: 'Ctrl+Shift+T',
        onTap: HomePage.newTab,
      ),
      MenuAction(
        icon: Icons.bolt,
        label: 'Quick commands…',
        shortcut: 'Ctrl+Shift+P',
        onTap: () => HomePage.openQuick(context),
      ),
      if (active != null)
        MenuAction(
          icon: Icons.tab,
          label: 'Current tab',
          children: _tabActions(context, active, withNew: false),
        ),
      const MenuDivider(),
      ..._look(context),
      const MenuDivider(),
      ..._app(context),
    ]);
  }

  static Future<void> tabList(BuildContext context, Offset at) {
    final m = Services.sessions;
    return showTbMenu(
        context,
        at,
        [
          const MenuHeader('Open tabs'),
          for (var i = 0; i < m.sessions.length; i++)
            MenuAction(
              icon: Icons.terminal,
              label: m.sessions[i].title,
              shortcut: i < 9 ? 'Alt+${i + 1}' : null,
              checked: i == m.activeIndex,
              onTap: () => m.select(i),
            ),
          const MenuDivider(),
          MenuAction(
            icon: Icons.add,
            label: 'New tab',
            shortcut: 'Ctrl+Shift+T',
            onTap: HomePage.newTab,
          ),
          MenuAction(
            icon: Icons.clear_all,
            label: 'Close all tabs',
            danger: true,
            onTap: () => m.closeAll(),
          ),
        ],
        width: 300);
  }
}
