import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../core/quick_commands.dart';
import '../services.dart';
import 'widgets.dart';

class _Entry {
  _Entry(this.group, this.item);

  final String group;
  final QuickItem item;

  String get haystack => '${item.name} ${item.command} $group'.toLowerCase();
}

Future<void> showCommandPalette(BuildContext context) async {
  final settings = Services.settings;
  final distro = Services.distro;
  final entries = <_Entry>[
    for (final i in QuickCommands.userItems(settings, distro))
      _Entry('My commands', i),
    for (final g in QuickCommands.builtin(distro))
      for (final i in g.items) _Entry(g.title, i),
  ];

  final picked = await showDialog<QuickItem>(
    context: context,
    barrierColor: Colors.black54,
    builder: (_) => _PaletteDialog(entries: entries, distroName: distro.name),
  );
  final session = Services.sessions.active;
  if (picked == null || session == null) {
    session?.focusNode.requestFocus();
    return;
  }
  if (!context.mounted) return;

  var command = picked.command;
  final holes = picked.placeholders;
  if (holes.isNotEmpty) {
    final values = <String, String>{};
    for (final h in holes) {
      final v = await askText(
        context,
        title: '${picked.name.replaceAll('…', '')}: $h',
        hint: h,
        mono: true,
        confirm: 'Use',
      );
      if (v == null) {
        session.focusNode.requestFocus();
        return;
      }
      values[h] = v.trim();
    }
    command = picked.fill(values);
  }
  session.runCommand(command, enter: picked.autoRun);
  session.focusNode.requestFocus();
}

class _PaletteDialog extends StatefulWidget {
  const _PaletteDialog({required this.entries, required this.distroName});

  final List<_Entry> entries;
  final String distroName;

  @override
  State<_PaletteDialog> createState() => _PaletteDialogState();
}

class _PaletteDialogState extends State<_PaletteDialog> {
  final _query = TextEditingController();
  String _q = '';
  int _cursor = 0;

  List<_Entry> get _filtered {
    final words = _q
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return widget.entries;
    return widget.entries
        .where((e) => words.every(e.haystack.contains))
        .toList();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final list = _filtered;
    if (_cursor >= list.length) _cursor = list.isEmpty ? 0 : list.length - 1;

    return Dialog(
      backgroundColor: p.surfaceLow,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: p.surfaceLowest,
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              child: Row(
                children: [
                  Text('>_ ',
                      style: TextStyle(
                          color: p.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                  Text('QUICK COMMANDS',
                      style: TextStyle(
                          color: p.foreground,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2)),
                  const Spacer(),
                  Text('ESC',
                      style: TextStyle(
                          color: p.subtle, fontSize: 9, letterSpacing: 0.8)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
              child: Focus(
                onKeyEvent: (node, event) {
                  if (event is! KeyDownEvent) return KeyEventResult.ignored;
                  final key = event.logicalKey;
                  if (key == LogicalKeyboardKey.arrowDown) {
                    setState(() => _cursor =
                        list.isEmpty ? 0 : (_cursor + 1) % list.length);
                    return KeyEventResult.handled;
                  }
                  if (key == LogicalKeyboardKey.arrowUp) {
                    setState(() => _cursor = list.isEmpty
                        ? 0
                        : (_cursor - 1 + list.length) % list.length);
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: TextField(
                  controller: _query,
                  autofocus: true,
                  style: TextStyle(color: p.foreground, fontSize: 13),
                  onChanged: (v) => setState(() {
                    _q = v;
                    _cursor = 0;
                  }),
                  onSubmitted: (_) {
                    if (list.isNotEmpty) {
                      Navigator.of(context).pop(list[_cursor].item);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'Search commands for ${widget.distroName}',
                    hintStyle: TextStyle(color: p.subtle, fontSize: 12),
                    prefixIcon: Padding(
                      padding: const EdgeInsets.only(left: 10, right: 8),
                      child: Text('>',
                          style: TextStyle(
                              color: p.primary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)),
                    ),
                    prefixIconConstraints:
                        const BoxConstraints(minWidth: 0, minHeight: 0),
                    filled: true,
                    fillColor: p.surfaceLowest,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: p.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: p.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.zero,
                      borderSide: BorderSide(color: p.primary, width: 2),
                    ),
                  ),
                ),
              ),
            ),
            Flexible(
              child: list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Nothing matches',
                          style: TextStyle(color: p.subtle)),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 12),
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final e = list[i];
                        final showHeader =
                            i == 0 || list[i - 1].group != e.group;
                        final selected = i == _cursor;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showHeader)
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 12, 16, 4),
                                child: Text('// ${e.group.toUpperCase()}',
                                    style: TextStyle(
                                        color: p.primary,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.1)),
                              ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: Material(
                                color: selected
                                    ? p.primaryContainer
                                    : Colors.transparent,
                                child: InkWell(
                                  onTap: () =>
                                      Navigator.of(context).pop(e.item),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(e.item.name,
                                                  style: TextStyle(
                                                      color: selected
                                                          ? p.onPrimaryContainer
                                                          : p.foreground,
                                                      fontSize: 12)),
                                              const SizedBox(height: 2),
                                              Text(e.item.command,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      color: selected
                                                          ? p.onPrimaryContainer
                                                          : p.subtle,
                                                      fontSize: 10,
                                                      fontFamily: 'monospace')),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Tooltip(
                                          message: e.item.autoRun
                                              ? 'Runs immediately'
                                              : 'Typed for you to review, press Enter to run',
                                          child: Icon(
                                            e.item.autoRun
                                                ? Icons.play_arrow
                                                : Icons.edit,
                                            size: 15,
                                            color: selected
                                                ? p.onPrimaryContainer
                                                : p.subtle,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
