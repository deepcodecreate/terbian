import 'package:flutter/material.dart';

import '../services.dart';
import '../terminal/session.dart';

class ExtraKeysBar extends StatelessWidget {
  const ExtraKeysBar({super.key, required this.session});

  final TerbianSession session;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    Widget key(String label, VoidCallback onTap, {ValueNotifier<bool>? armed}) {
      Widget build(bool on) => _KeyCap(label: label, on: on, onTap: onTap);
      if (armed == null) return build(false);
      return ValueListenableBuilder<bool>(
        valueListenable: armed,
        builder: (_, on, __) => build(on),
      );
    }

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: p.surfaceLowest,
        border: Border(top: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            key('CTRL',
                () => session.ctrlArmed.value = !session.ctrlArmed.value,
                armed: session.ctrlArmed),
            key('ALT', () => session.altArmed.value = !session.altArmed.value,
                armed: session.altArmed),
            key('ESC', () => session.sendRaw('\u001b')),
            key('TAB', () => session.sendRaw('\t')),
            key('-', () => session.sendRaw('-')),
            key('/', () => session.sendRaw('/')),
            key('|', () => session.sendRaw('|')),
            key('HOME', () => session.sendRaw('\u001b[H')),
            key('END', () => session.sendRaw('\u001b[F')),
            key('PGUP', () => session.sendRaw('\u001b[5~')),
            key('PGDN', () => session.sendRaw('\u001b[6~')),
            key('↑', () => session.sendRaw('\u001b[A')),
            key('↓', () => session.sendRaw('\u001b[B')),
            key('←', () => session.sendRaw('\u001b[D')),
            key('→', () => session.sendRaw('\u001b[C')),
          ],
        ),
      ),
    );
  }
}

class _KeyCap extends StatefulWidget {
  const _KeyCap({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  State<_KeyCap> createState() => _KeyCapState();
}

class _KeyCapState extends State<_KeyCap> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final lit = widget.on || _hover;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            constraints: const BoxConstraints(minWidth: 42, minHeight: 28),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  widget.on ? p.primary : (_hover ? p.surfaceHigh : p.surface),
              border: Border.all(
                color: widget.on ? p.primary : p.border,
              ),
            ),
            child: Text(
              widget.label,
              style: TextStyle(
                color: widget.on ? p.onPrimary : (lit ? p.foreground : p.muted),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
