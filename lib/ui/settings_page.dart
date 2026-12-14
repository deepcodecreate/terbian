import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/palette.dart';
import '../core/settings.dart';
import '../services.dart';
import 'appearance_page.dart';
import 'quick_commands_page.dart';
import 'themes_page.dart';
import 'widgets.dart';

class FontCatalog {
  static List<String>? _cache;

  static const _fallback = [
    'monospace',
    'JetBrains Mono',
    'Fira Code',
    'Cascadia Code',
    'Source Code Pro',
    'Hack',
    'DejaVu Sans Mono',
    'Ubuntu Mono',
    'Noto Sans Mono',
    'Iosevka',
  ];

  static Future<List<String>> load() async {
    if (_cache != null) return _cache!;
    final names = <String>{'monospace'};
    try {
      final r = await Process.run('fc-list', [':spacing=mono', 'family'])
          .timeout(const Duration(seconds: 3));
      if (r.exitCode == 0) {
        for (final line in r.stdout.toString().split('\n')) {
          final first = line.split(',').first.trim();
          if (first.isNotEmpty) names.add(first);
        }
      }
    } catch (_) {}
    if (names.length < 3) names.addAll(_fallback);
    _cache = names.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return _cache!;
  }
}

List<String> readShells() {
  final out = <String>[];
  try {
    for (final line in File('/etc/shells').readAsLinesSync()) {
      final t = line.trim();
      if (t.startsWith('/') && File(t).existsSync() && !out.contains(t)) {
        out.add(t);
      }
    }
  } catch (_) {}
  return out;
}

class _Entry {
  const _Entry(this.group, this.title, this.keywords, this.row);

  final String group;
  final String title;
  final String keywords;
  final Widget row;
}

class _Section {
  const _Section(this.label, this.blurb, this.icon, this.entries);

  final String label;
  final String blurb;
  final IconData icon;
  final List<_Entry> entries;
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int _index = 0;
  final TextEditingController _query = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  @override
  void dispose() {
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  String get _q => _query.text.trim().toLowerCase();

  void _escape() {
    if (_query.text.isNotEmpty) {
      setState(_query.clear);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _pickFont(BuildContext context) async {
    final s = Services.settings;
    final fonts = await FontCatalog.load();
    if (!context.mounted) return;
    final picked = await showOptionPicker<String>(
      context,
      title: 'Terminal font',
      searchable: true,
      selected: s.fontFamily,
      options: [
        for (final f in fonts)
          PickerOption(f, f, subtitle: '0Oo1lI {}[]() -> =>', fontFamily: f),
      ],
      footerLabel: 'Type a font name…',
      footerAction: (ctx) async {
        final v = await askText(ctx,
            title: 'Font family name', hint: 'e.g. Victor Mono');
        final t = v?.trim() ?? '';
        return t.isEmpty ? null : t;
      },
    );
    if (picked != null) s.fontFamily = picked;
  }

  Future<void> _pickShell(BuildContext context) async {
    final s = Services.settings;
    final picked = await showOptionPicker<String>(
      context,
      title: 'Shell',
      selected: s.shell,
      options: [
        const PickerOption('', 'Login shell of this user',
            subtitle: 'Uses whatever your account is set to'),
        for (final sh in readShells())
          PickerOption(sh, sh, fontFamily: 'monospace'),
      ],
    );
    if (picked != null) s.shell = picked;
  }

  List<_Section> _sections(BuildContext context) {
    final s = Services.settings;
    final p = context.pal;
    final distro = Services.distro;
    Widget chevron() => Icon(Icons.chevron_right, color: p.hintText);

    return [
      _Section('Appearance', 'Colors, fonts and the cursor',
          Icons.palette_outlined, [
        _Entry(
          'Look',
          'Terminal colors and background',
          'theme color prompt emblem image wallpaper',
          SettingsRow(
            icon: Icons.color_lens_outlined,
            title: 'Terminal colors and background',
            subtitle: s.wmEmblem == 'none'
                ? 'Themes, prompt, emblem and image'
                : 'Themes, prompt, emblem and image · emblem on',
            trailing: chevron(),
            onTap: () =>
                Navigator.of(context).push(tbRoute(const ThemesPage())),
          ),
        ),
        _Entry(
          'Look',
          'App appearance',
          'material accent seed palette contrast dark light',
          SettingsRow(
            icon: Icons.auto_awesome_outlined,
            title: 'App appearance',
            subtitle: 'Colors and contrast',
            trailing: chevron(),
            onTap: () =>
                Navigator.of(context).push(tbRoute(const AppearancePage())),
          ),
        ),
        _Entry(
          'Text',
          'Font',
          'typeface family monospace',
          SettingsRow(
            icon: Icons.font_download_outlined,
            title: 'Font',
            subtitle: s.fontFamily,
            trailing: chevron(),
            onTap: () => _pickFont(context),
          ),
        ),
        _Entry(
          'Text',
          'Text size and spacing',
          'font size line height padding zoom',
          SettingsRow(
            icon: Icons.format_size,
            title: 'Text size and spacing',
            subtitle: 'Ctrl+= and Ctrl+- also change the size',
            below: Column(
              children: [
                SliderRow(
                  label: 'Font size',
                  value: s.fontSize,
                  min: 8,
                  max: 32,
                  divisions: 24,
                  suffix: ' pt',
                  onChanged: (v) => s.fontSize = v.roundToDouble(),
                ),
                SliderRow(
                  label: 'Line height',
                  value: s.lineHeight,
                  min: 1.0,
                  max: 1.8,
                  divisions: 16,
                  decimals: 2,
                  onChanged: (v) => s.lineHeight = (v * 20).round() / 20,
                ),
                SliderRow(
                  label: 'Inner padding',
                  value: s.padding.toDouble(),
                  min: 0,
                  max: 32,
                  divisions: 32,
                  suffix: ' px',
                  onChanged: (v) => s.padding = v.round(),
                ),
              ],
            ),
          ),
        ),
        _Entry(
          'Cursor',
          'Cursor shape',
          'block bar underline caret',
          SettingsRow(
            icon: Icons.text_fields,
            title: 'Cursor shape',
            below: ChipRow<CursorShape>(
              options: const [
                ('Block', CursorShape.block),
                ('Bar', CursorShape.bar),
                ('Underline', CursorShape.underline),
              ],
              selected: s.cursorShape,
              onChanged: (v) => s.cursorShape = v,
            ),
          ),
        ),
        _Entry(
          'Cursor',
          'Blink cursor',
          'flash blink caret',
          SwitchRow(
            icon: Icons.flash_on,
            title: 'Blink cursor',
            subtitle: 'The cursor flashes while you think',
            value: s.cursorBlink,
            onChanged: (v) => s.cursorBlink = v,
          ),
        ),
      ]),
      _Section('Terminal', 'Shell, input and tabs', Icons.terminal, [
        _Entry(
          'Shell',
          'Shell',
          'bash zsh fish login program',
          SettingsRow(
            icon: Icons.terminal,
            title: 'Shell',
            subtitle: s.shell.isEmpty ? 'Login shell of this user' : s.shell,
            trailing: chevron(),
            onTap: () => _pickShell(context),
          ),
        ),
        _Entry(
          'Shell',
          'New tabs start in',
          'directory folder home cwd working',
          SettingsRow(
            icon: Icons.folder_open,
            title: 'New tabs start in',
            below: ChipRow<StartDir>(
              options: const [
                ('Home folder', StartDir.home),
                ('Current tab’s folder', StartDir.current)
              ],
              selected: s.startDir,
              onChanged: (v) => s.startDir = v,
            ),
          ),
        ),
        _Entry(
          'Shell',
          'Scrollback',
          'history lines buffer memory',
          SettingsRow(
            icon: Icons.history,
            title: 'Scrollback',
            subtitle: 'Applies to tabs you open next',
            below: SliderRow(
              label: 'Lines kept',
              value: s.scrollback.toDouble(),
              min: 500,
              max: 50000,
              onChanged: (v) => s.scrollback = (v / 500).round() * 500,
            ),
          ),
        ),
        _Entry(
          'Input and output',
          'Copy on select',
          'clipboard selection mouse',
          SwitchRow(
            icon: Icons.copy,
            title: 'Copy on select',
            subtitle: 'Selecting text copies it right away',
            value: s.copyOnSelect,
            onChanged: (v) => s.copyOnSelect = v,
          ),
        ),
        _Entry(
          'Input and output',
          'Visual bell',
          'flash beep notification sound',
          SwitchRow(
            icon: Icons.notifications_none,
            title: 'Visual bell',
            subtitle: 'Flash the terminal when a program rings the bell',
            value: s.visualBell,
            onChanged: (v) => s.visualBell = v,
          ),
        ),
        _Entry(
          'Input and output',
          'Extra keys bar',
          'ctrl alt esc tab arrows touch keyboard',
          SwitchRow(
            icon: Icons.keyboard,
            title: 'Extra keys bar',
            subtitle: 'CTRL, ALT, ESC, TAB and arrows under the terminal',
            value: s.extraKeys,
            onChanged: (v) => s.extraKeys = v,
          ),
        ),
        _Entry(
          'Input and output',
          'Smart error hints',
          'help fix suggestion error not found',
          SwitchRow(
            icon: Icons.lightbulb_outline,
            title: 'Smart error hints',
            subtitle:
                'Explain common errors for ${distro.name} and offer a fix',
            value: s.smartHints,
            onChanged: (v) => s.smartHints = v,
          ),
        ),
        _Entry(
          'Tabs',
          'Close tab when the shell exits',
          'exit close tab',
          SwitchRow(
            icon: Icons.tab_unselected,
            title: 'Close tab when the shell exits',
            value: s.closeOnExit,
            onChanged: (v) => s.closeOnExit = v,
          ),
        ),
        _Entry(
          'Tabs',
          'Quit when the last tab closes',
          'exit quit last tab window',
          SwitchRow(
            icon: Icons.exit_to_app,
            title: 'Quit when the last tab closes',
            value: s.exitOnLastTab,
            onChanged: (v) => s.exitOnLastTab = v,
          ),
        ),
      ]),
      _Section('Shortcuts', 'Keys that work anywhere in Terbian',
          Icons.keyboard_alt_outlined, [
        for (final (group, title, keys) in const [
          ('Tabs', 'New tab', 'Ctrl+Shift+T'),
          ('Tabs', 'Close tab', 'Ctrl+Shift+W'),
          ('Tabs', 'Duplicate tab', 'Ctrl+Shift+D'),
          ('Tabs', 'Next tab', 'Ctrl+Tab'),
          ('Tabs', 'Previous tab', 'Ctrl+Shift+Tab'),
          ('Tabs', 'Go to tab 1 to 9', 'Alt+1'),
          ('Editing', 'Copy', 'Ctrl+Shift+C'),
          ('Editing', 'Paste', 'Ctrl+Shift+V'),
          ('Editing', 'Zoom in', 'Ctrl+='),
          ('Editing', 'Zoom out', 'Ctrl+-'),
          ('Editing', 'Reset zoom', 'Ctrl+0'),
          ('App', 'Quick commands', 'Ctrl+Shift+P'),
          ('App', 'Settings', 'Ctrl+,'),
        ])
          _Entry(group, title, 'shortcut key $keys',
              _ShortcutRow(title: title, keys: keys)),
      ]),
      _Section('Data and about', 'Your commands, files and this build',
          Icons.shield_outlined, [
        _Entry(
          'Your data',
          'My quick commands',
          'saved commands snippets palette',
          SettingsRow(
            icon: Icons.bolt,
            title: 'My quick commands',
            subtitle: 'Your own saved commands for the quick menu',
            trailing: chevron(),
            onTap: () =>
                Navigator.of(context).push(tbRoute(const QuickCommandsPage())),
          ),
        ),
        _Entry(
          'Your data',
          'Settings file',
          'json config path backup',
          SettingsRow(
            icon: Icons.description_outlined,
            title: 'Settings file',
            subtitle: s.filePath,
            trailing: TbIconButton(
              icon: Icons.copy,
              tooltip: 'Copy path',
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: s.filePath));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Path copied'),
                        duration: Duration(seconds: 2)),
                  );
                }
              },
            ),
          ),
        ),
        _Entry(
          'Your data',
          'Reset all settings',
          'default restore clear',
          SettingsRow(
            icon: Icons.restart_alt,
            title: 'Reset all settings',
            subtitle: 'Back to the defaults. Your files are not touched.',
            danger: true,
            onTap: () async {
              final ok = await askConfirm(
                context,
                'Reset settings?',
                'Themes, fonts, background and every other option return to their defaults.',
                confirm: 'Reset',
              );
              if (ok) await s.reset();
            },
          ),
        ),
        _Entry(
          'About',
          'Version',
          'about build distro',
          SettingsRow(
            icon: Icons.info_outline,
            title: 'Version',
            subtitle: 'Terbian 1.0.0 · ${distro.name}',
          ),
        ),
        _Entry(
          'About',
          'GitHub',
          'source code link github',
          SettingsRow(
            icon: Icons.link,
            title: 'GitHub',
            subtitle: 'github.com/deepcodecreate/terbian',
            trailing: Icon(Icons.open_in_new, size: 18, color: p.hintText),
            onTap: () {
              Process.run(
                      'xdg-open', ['https://github.com/deepcodecreate/terbian'])
                  .catchError((_) => ProcessResult(0, 1, '', ''));
            },
          ),
        ),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Services.settings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final p = context.pal;
        final sections = _sections(context);
        final index = _index.clamp(0, sections.length - 1);
        return Scaffold(
          backgroundColor: p.background,
          body: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyF, control: true):
                  () => _searchFocus.requestFocus(),
              const SingleActivator(LogicalKeyboardKey.escape): _escape,
            },
            child: Focus(
              autofocus: true,
              child: Column(
                children: [
                  const TbPageHeader(
                      title: 'Settings', subtitle: 'System preferences'),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, c) {
                        final narrow = c.maxWidth < 760;
                        final content = _content(context, sections, index);
                        if (narrow) {
                          return Column(
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 0),
                                child: _search(context),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 4),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: ChipRow<int>(
                                      options: [
                                        for (var i = 0;
                                            i < sections.length;
                                            i++)
                                          (sections[i].label, i)
                                      ],
                                      selected: index,
                                      onChanged: (v) => setState(() {
                                        _index = v;
                                        _query.clear();
                                      }),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(child: content),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            _Sidebar(
                              search: _search(context),
                              sections: sections,
                              index: _q.isEmpty ? index : -1,
                              onSelect: (i) => setState(() {
                                _index = i;
                                _query.clear();
                              }),
                            ),
                            Expanded(child: content),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _search(BuildContext context) {
    final p = context.pal;
    return Semantics(
      textField: true,
      label: 'Search settings',
      child: TextField(
        controller: _query,
        focusNode: _searchFocus,
        style: TextStyle(color: p.foreground, fontSize: 14),
        onChanged: (_) => setState(() {}),
        decoration: tbInputDecoration(
          p,
          hint: 'Search settings  (Ctrl+F)',
          icon: Icons.search,
          suffix: _query.text.isEmpty
              ? null
              : TbIconButton(
                  icon: Icons.close,
                  tooltip: 'Clear search',
                  size: 32,
                  onTap: () => setState(_query.clear),
                ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, List<_Section> sections, int index) {
    final p = context.pal;
    final q = _q;
    final children = <Widget>[];

    if (q.isNotEmpty) {
      var total = 0;
      for (final sec in sections) {
        final hits = [
          for (final e in sec.entries)
            if ('${e.title} ${e.keywords} ${e.group} ${sec.label}'
                .toLowerCase()
                .contains(q))
              e,
        ];
        if (hits.isEmpty) continue;
        total += hits.length;
        children.add(_heading(p, sec.label, null, small: true));
        children.add(SettingsCard(children: [for (final e in hits) e.row]));
        children.add(const SizedBox(height: 8));
      }
      if (total == 0) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 64),
            child: Column(
              children: [
                Icon(Icons.search_off, size: 44, color: p.hintText),
                const SizedBox(height: 12),
                Text('No settings match “${_query.text.trim()}”',
                    style: TextStyle(
                        color: p.foreground,
                        fontSize: 16,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('Try another word, like “font”, “cursor” or “tab”.',
                    style: TextStyle(color: p.pageHintText, fontSize: 13)),
              ],
            ),
          ),
        );
      } else {
        children.insert(
          0,
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Semantics(
              liveRegion: true,
              child: Text('$total result${total == 1 ? '' : 's'}',
                  style: TextStyle(color: p.pageHintText, fontSize: 13)),
            ),
          ),
        );
      }
    } else {
      final sec = sections[index];
      children.add(_heading(p, sec.label, sec.blurb));
      String? current;
      var bucket = <Widget>[];
      void flush() {
        if (bucket.isEmpty) return;
        children.add(SettingsCard(children: bucket));
        bucket = [];
      }

      for (final e in sec.entries) {
        if (e.group != current) {
          flush();
          current = e.group;
          children.add(_groupTitle(p, e.group));
        }
        bucket.add(e.row);
      }
      flush();
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          key: ValueKey('$index-${q.isEmpty}'),
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 48),
          children: children,
        ),
      ),
    );
  }

  Widget _heading(TbPalette p, String title, String? blurb,
      {bool small = false}) {
    return Padding(
      padding: EdgeInsets.only(top: small ? 16 : 0, bottom: small ? 8 : 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('>_ ',
                  style: TextStyle(
                      color: p.primary,
                      fontSize: small ? 11 : 13,
                      fontWeight: FontWeight.w700)),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      color: p.foreground,
                      fontSize: small ? 12 : 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: small ? 1.0 : 1.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (blurb != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 24),
              child: Text(blurb,
                  style: TextStyle(color: p.pageHintText, fontSize: 11.5)),
            ),
        ],
      ),
    );
  }

  Widget _groupTitle(TbPalette p, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 7),
      child: Semantics(
        header: true,
        child: Text(
          '// ${text.toUpperCase()}',
          style: TextStyle(
            color: p.primary,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.search,
    required this.sections,
    required this.index,
    required this.onSelect,
  });

  final Widget search;
  final List<_Section> sections;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      width: 240,
      color: p.surfaceLowest,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          search,
          const SizedBox(height: 16),
          for (var i = 0; i < sections.length; i++) ...[
            _NavItem(
              icon: sections[i].icon,
              label: sections[i].label,
              selected: i == index,
              onTap: () => onSelect(i),
            ),
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem(
      {required this.icon,
      required this.label,
      required this.selected,
      required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final fg = selected ? p.onPrimaryContainer : p.foreground;
    return TbFocusable(
      selected: selected,
      radio: true,
      onTap: onTap,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? p.primaryContainer : Colors.transparent,
          border: Border(
            left: BorderSide(
              color: selected ? p.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                size: 15, color: selected ? p.onPrimaryContainer : p.bodyText),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.title, required this.keys});

  final String title;
  final String keys;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: TextStyle(
                      color: p.foreground,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500)),
            ),
            KeyCaps(keys),
          ],
        ),
      ),
    );
  }
}
