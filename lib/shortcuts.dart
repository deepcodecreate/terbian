import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services.dart';
import 'ui/home_page.dart';
import 'ui/settings_page.dart';
import 'ui/widgets.dart';

class AppShortcuts {
  static bool _installed = false;

  static void install() {
    if (_installed) return;
    _installed = true;
    HardwareKeyboard.instance.addHandler(_handle);
  }

  static bool get _modalOpen =>
      Services.navigatorKey.currentState?.canPop() ?? false;

  static bool _handle(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (_modalOpen) return false;
    final kb = HardwareKeyboard.instance;
    final ctrl = kb.isControlPressed;
    final shift = kb.isShiftPressed;
    final alt = kb.isAltPressed;
    final key = event.logicalKey;
    final manager = Services.sessions;
    final settings = Services.settings;
    final ctx = Services.navigatorKey.currentState?.overlay?.context;

    if (ctrl && shift && !alt) {
      if (key == LogicalKeyboardKey.keyT) {
        HomePage.newTab();
        return true;
      }
      if (key == LogicalKeyboardKey.keyW) {
        final s = manager.active;
        if (s != null) manager.close(s);
        return true;
      }
      if (key == LogicalKeyboardKey.keyC) {
        manager.active?.copySelection();
        return true;
      }
      if (key == LogicalKeyboardKey.keyV) {
        manager.active?.pasteClipboard();
        return true;
      }
      if (key == LogicalKeyboardKey.keyP && ctx != null) {
        HomePage.openQuick(ctx);
        return true;
      }
      if (key == LogicalKeyboardKey.keyD) {
        final s = manager.active;
        if (s != null) manager.duplicate(s);
        return true;
      }
      if (key == LogicalKeyboardKey.tab) {
        manager.previous();
        return true;
      }
    }

    if (ctrl && !shift && !alt) {
      if (key == LogicalKeyboardKey.tab || key == LogicalKeyboardKey.pageDown) {
        manager.next();
        return true;
      }
      if (key == LogicalKeyboardKey.pageUp) {
        manager.previous();
        return true;
      }
      if (key == LogicalKeyboardKey.comma && ctx != null) {
        Navigator.of(ctx).push(tbRoute(const SettingsPage()));
        return true;
      }
    }

    if (ctrl && !alt) {
      if (key == LogicalKeyboardKey.equal ||
          key == LogicalKeyboardKey.add ||
          key == LogicalKeyboardKey.numpadAdd) {
        settings.fontSize = settings.fontSize + 1;
        return true;
      }
      if (!shift &&
          (key == LogicalKeyboardKey.minus ||
              key == LogicalKeyboardKey.numpadSubtract)) {
        settings.fontSize = settings.fontSize - 1;
        return true;
      }
      if (!shift &&
          (key == LogicalKeyboardKey.digit0 ||
              key == LogicalKeyboardKey.numpad0)) {
        settings.fontSize = 14;
        return true;
      }
    }

    if (alt && !ctrl && !shift) {
      const digits = [
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit3,
        LogicalKeyboardKey.digit4,
        LogicalKeyboardKey.digit5,
        LogicalKeyboardKey.digit6,
        LogicalKeyboardKey.digit7,
        LogicalKeyboardKey.digit8,
        LogicalKeyboardKey.digit9,
      ];
      final i = digits.indexOf(key);
      if (i >= 0 && i < manager.sessions.length) {
        manager.select(i);
        return true;
      }
    }
    return false;
  }
}
