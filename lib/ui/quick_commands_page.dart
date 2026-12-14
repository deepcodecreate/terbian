import 'package:flutter/material.dart';

import '../core/quick_commands.dart';
import '../services.dart';
import 'widgets.dart';

class QuickCommandsPage extends StatefulWidget {
  const QuickCommandsPage({super.key});

  @override
  State<QuickCommandsPage> createState() => _QuickCommandsPageState();
}

class _QuickCommandsPageState extends State<QuickCommandsPage> {
  late List<QuickItem> _items;

  @override
  void initState() {
    super.initState();
    _items = QuickCommands.userItems(Services.settings, Services.distro);
  }

  void _save() => QuickCommands.saveUserItems(Services.settings, _items);

  Future<void> _edit({int? index}) async {
    final existing = index == null ? null : _items[index];
    final name = await askText(context,
        title: existing == null ? 'New command' : 'Edit name',
        initial: existing?.name ?? '',
        hint: 'Name');
    if (name == null || name.trim().isEmpty || !mounted) return;
    final cmd = await askText(context,
        title: 'Command',
        initial: existing?.command ?? '',
        hint: 'Use {name} for a value to ask each time',
        mono: true);
    if (cmd == null || cmd.trim().isEmpty) return;
    final item = QuickItem(name: name.trim(), command: cmd.trim(), user: true);
    setState(() {
      if (index == null) {
        _items.add(item);
      } else {
        _items[index] = item;
      }
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return PageShell(
      title: 'My quick commands',
      subtitle: 'Shown first in the quick menu (Ctrl+Shift+P)',
      actions: [
        FilledButton.icon(
          onPressed: _edit,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add command'),
        ),
        const SizedBox(width: 8),
      ],
      children: [
        const SizedBox(height: 12),
        const HelpText(
            'Write {value} inside a command and Terbian asks for it each time you use it.'),
        if (_items.isEmpty)
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.bolt, size: 40, color: p.hintText),
                  const SizedBox(height: 12),
                  Text('No commands yet',
                      style: TextStyle(
                          color: p.foreground,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('Add the ones you type all the time.',
                      style: TextStyle(color: p.hintText, fontSize: 13)),
                ],
              ),
            ),
          )
        else
          SettingsCard(children: [
            for (var i = 0; i < _items.length; i++)
              SettingsRow(
                icon: Icons.terminal,
                title: _items[i].name,
                subtitle: _items[i].command,
                onTap: () => _edit(index: i),
                trailing: TbIconButton(
                  icon: Icons.delete_outline,
                  tooltip: 'Delete ${_items[i].name}',
                  onTap: () {
                    setState(() => _items.removeAt(i));
                    _save();
                  },
                ),
              ),
          ]),
      ],
    );
  }
}
