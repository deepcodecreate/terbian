import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/distro.dart';
import '../core/settings.dart';
import 'session.dart';

class SessionManager extends ChangeNotifier {
  SessionManager(this.settings, this.distro);

  final AppSettings settings;
  final DistroInfo distro;

  final List<TerbianSession> sessions = [];
  int _nextId = 1;
  int activeIndex = 0;

  TerbianSession? get active => sessions.isEmpty
      ? null
      : sessions[activeIndex.clamp(0, sessions.length - 1)];

  Future<TerbianSession> create({String? cwd, bool select = true}) async {
    String? dir = cwd;
    if (dir == null && settings.startDir == StartDir.current) dir = active?.cwd;
    final s = TerbianSession(
      id: _nextId++,
      settings: settings,
      distro: distro,
      startDir: dir,
    );
    s.onExit = _handleExit;
    sessions.add(s);
    if (select) activeIndex = sessions.length - 1;
    notifyListeners();
    await s.start();
    return s;
  }

  void _handleExit(TerbianSession s, int? code) {
    if (settings.closeOnExit) {
      close(s);
    } else {
      s.terminal.write(
          '\r\n[process exited${code == null ? '' : ' with code $code'}]\r\n');
    }
  }

  void select(int index) {
    if (index < 0 || index >= sessions.length || index == activeIndex) return;
    activeIndex = index;
    notifyListeners();
  }

  void next() {
    if (sessions.length > 1) select((activeIndex + 1) % sessions.length);
  }

  void previous() {
    if (sessions.length > 1) {
      select((activeIndex - 1 + sessions.length) % sessions.length);
    }
  }

  Future<void> close(TerbianSession s) async {
    final i = sessions.indexOf(s);
    if (i < 0) return;
    sessions.removeAt(i);
    if (activeIndex >= sessions.length) activeIndex = sessions.length - 1;
    if (i < activeIndex) activeIndex -= 1;
    if (activeIndex < 0) activeIndex = 0;
    notifyListeners();
    await s.dispose0();
    if (sessions.isEmpty) {
      if (settings.exitOnLastTab) {
        exit(0);
      } else {
        await create();
      }
    }
  }

  Future<void> closeOthers(TerbianSession keep) async {
    final others = sessions.where((s) => s != keep).toList();
    sessions
      ..clear()
      ..add(keep);
    activeIndex = 0;
    notifyListeners();
    for (final s in others) {
      await s.dispose0();
    }
  }

  Future<void> closeToRight(TerbianSession from) async {
    final i = sessions.indexOf(from);
    if (i < 0 || i >= sessions.length - 1) return;
    final gone = sessions.sublist(i + 1);
    sessions.removeRange(i + 1, sessions.length);
    if (activeIndex >= sessions.length) activeIndex = sessions.length - 1;
    notifyListeners();
    for (final s in gone) {
      await s.dispose0();
    }
  }

  Future<void> closeAll() async {
    final all = List<TerbianSession>.from(sessions);
    sessions.clear();
    notifyListeners();
    for (final s in all) {
      await s.dispose0();
    }
    if (settings.exitOnLastTab) {
      exit(0);
    } else {
      await create();
    }
  }

  Future<void> duplicate(TerbianSession s) => create(cwd: s.cwd);

  void reorder(int from, int to) {
    if (from < 0 || from >= sessions.length) return;
    final current = active;
    final session = sessions.removeAt(from);
    final target = to.clamp(0, sessions.length).toInt();
    sessions.insert(target, session);
    if (current != null) activeIndex = sessions.indexOf(current);
    notifyListeners();
  }

  void move(int from, int to) {
    if (from < 0 || from >= sessions.length) return;
    var target = to;
    if (target > from) target -= 1;
    if (target < 0 || target >= sessions.length || target == from) return;
    final current = active;
    final s = sessions.removeAt(from);
    sessions.insert(target, s);
    if (current != null) activeIndex = sessions.indexOf(current);
    notifyListeners();
  }
}
