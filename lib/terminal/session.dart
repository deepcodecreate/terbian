import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show FocusNode, ScrollController;
import 'package:xterm/xterm.dart';

import '../core/distro.dart';
import '../core/error_hints.dart';
import '../core/native.dart';
import '../core/prompt_style.dart';
import '../core/settings.dart';

const _shellNames = {
  'bash',
  'zsh',
  'fish',
  'sh',
  'dash',
  'ksh',
  'mksh',
  'csh',
  'tcsh',
  'ash',
  'nu',
  'nushell',
  'elvish',
  'xonsh',
  'pwsh',
  'powershell',
  'osh',
  'ion',
  'yash',
  'busybox',
};

bool _isShellName(String value) {
  var name = value.trim().toLowerCase();
  if (name.startsWith('-')) name = name.substring(1);
  return _shellNames.contains(name);
}

class TerbianSession extends ChangeNotifier {
  TerbianSession({
    required this.id,
    required this.settings,
    required this.distro,
    this.startDir,
  }) {
    terminal = Terminal(
      maxLines: settings.scrollback,
      onBell: () => bell.value++,
      onTitleChange: (t) => _oscTitle = t,
    );
    controller = TerminalController();
    terminal.onOutput = _onUserInput;
    terminal.onResize = (cols, rows, pw, ph) {
      final h = _pty;
      if (h != null) TerbianCore.instance.resize(h.fd, cols, rows);
    };
  }

  final int id;
  final AppSettings settings;
  final DistroInfo distro;
  final String? startDir;

  late final Terminal terminal;
  late final TerminalController controller;

  final FocusNode focusNode = FocusNode();
  final ScrollController scroll = ScrollController();
  final ValueNotifier<int> output = ValueNotifier(0);
  final ValueNotifier<int> bell = ValueNotifier(0);
  final ValueNotifier<Hint?> hint = ValueNotifier(null);
  final ValueNotifier<bool> ctrlArmed = ValueNotifier(false);
  final ValueNotifier<bool> altArmed = ValueNotifier(false);

  void Function(TerbianSession session, int? exitCode)? onExit;

  PtyHandle? _pty;
  PtyReader? _reader;
  Timer? _poll;
  Timer? _hintTimer;
  Timer? _outputTimer;
  String _recent = '';
  String? _lastHint;
  String _oscTitle = '';
  String _autoTitle = 'Terminal';
  String? customTitle;
  String? cwd;
  bool _disposed = false;
  bool exited = false;

  final StringBuffer _decoded = StringBuffer();
  final StringBuffer _pendingOutput = StringBuffer();
  late final Sink<List<int>> _utf8 = const Utf8Decoder(allowMalformed: true)
      .startChunkedConversion(StringConversionSink.fromStringSink(_decoded));

  static const _outputFlushInterval = Duration(milliseconds: 8);
  static const _flushPendingOutputAt = 256 * 1024;

  String get title => customTitle ?? _autoTitle;

  String get shellName {
    var shell = settings.shell;
    if (shell.isEmpty) shell = Platform.environment['SHELL'] ?? '';
    if (shell.isEmpty) return 'shell';
    final base = shell.split('/').last.trim();
    return base.isEmpty ? shell : base;
  }

  Future<bool> start() async {
    final core = TerbianCore.instance;
    final style = PromptStyle.byId(settings.promptId);
    final rc = PromptStyle.writeRcFile(style) ?? '';
    final dir = startDir ?? Platform.environment['HOME'] ?? '/';
    final handle = core.open(
      shell: settings.shell,
      rcFile: rc,
      cwd: dir,
      cols: terminal.viewWidth,
      rows: terminal.viewHeight,
    );
    if (handle == null) {
      terminal.write('Terbian could not start a shell (forkpty failed).\r\n');
      return false;
    }
    _pty = handle;
    try {
      final reader = await PtyReader.start(
        fd: handle.fd,
        onData: _onBytes,
        onEof: _onEof,
      );
      if (_disposed) {
        await reader.stop();
        return false;
      }
      _reader = reader;
    } catch (e) {
      if (_disposed) return false;
      TerbianCore.instance.close(handle.fd, handle.pid);
      _pty = null;
      terminal.write('\r\nTerbian could not read from the shell: $e\r\n');
      return false;
    }
    if (_disposed) return false;
    _poll = Timer.periodic(
        const Duration(milliseconds: 1500), (_) => _refreshTitle());
    _refreshTitle();
    return true;
  }

  void _onBytes(Uint8List data) {
    if (_disposed) return;
    _utf8.add(data);
    final text = _decoded.toString();
    _decoded.clear();
    _queueOutput(text);
  }

  void _queueOutput(String text) {
    if (_disposed || text.isEmpty) return;
    _pendingOutput.write(text);

    if (_pendingOutput.length >= _flushPendingOutputAt) {
      _flushOutput();
      return;
    }
    _outputTimer ??= Timer(_outputFlushInterval, _flushOutput);
  }

  void _flushOutput() {
    _outputTimer?.cancel();
    _outputTimer = null;
    if (_disposed || _pendingOutput.isEmpty) return;

    final text = _pendingOutput.toString();
    _pendingOutput.clear();
    terminal.write(text);
    output.value++;
    if (settings.smartHints) _feedHints(text);
  }

  void _onEof() {
    if (_disposed || exited) return;
    _flushOutput();
    exited = true;
    final code =
        _pty == null ? null : TerbianCore.instance.exitCodeIfDead(_pty!.pid);
    onExit?.call(this, code);
    notifyListeners();
  }

  void _onUserInput(String data) {
    final h = _pty;
    if (h == null || exited) return;
    var out = data;
    if (ctrlArmed.value && out.length == 1) {
      final c = out.codeUnitAt(0);
      if (c >= 0x40 && c <= 0x7e) {
        out = String.fromCharCode(c & 0x1f);
      } else if (c >= 0x61 && c <= 0x7a) {
        out = String.fromCharCode(c - 0x60);
      }
      ctrlArmed.value = false;
    }
    if (altArmed.value && out.isNotEmpty && out.codeUnitAt(0) != 0x1b) {
      out = '\u001b$out';
      altArmed.value = false;
    }
    if (out.contains('\r') && hint.value != null) hint.value = null;
    TerbianCore.instance.write(h.fd, Uint8List.fromList(utf8.encode(out)));
  }

  void sendRaw(String data) => _onUserInput(data);

  void runCommand(String command, {bool enter = true}) {
    terminal.paste(command);
    if (enter) _onUserInput('\r');
  }

  Future<void> pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text != null && text.isNotEmpty) terminal.paste(text);
  }

  Future<bool> copySelection() async {
    final range = controller.selection;
    if (range == null) return false;
    final text = terminal.buffer.getText(range);
    if (text.isEmpty) return false;
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  }

  bool get hasSelection => controller.selection != null;

  void clearScreen() => _onUserInput('\f');

  void resetTerminal() => terminal.write('\x1bc');

  void _feedHints(String chunk) {
    _recent += chunk;
    if (_recent.length > 6000) {
      _recent = _recent.substring(_recent.length - 4000);
    }
    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(milliseconds: 400), () {
      if (_disposed) return;
      final tail = _recent.length > 2500
          ? _recent.substring(_recent.length - 2500)
          : _recent;
      final found = ErrorHints.analyze(tail, distro);
      if (found == null) return;
      if (found.fingerprint == _lastHint) return;
      _lastHint = found.fingerprint;
      hint.value = found;
    });
  }

  void dismissHint() => hint.value = null;

  void applyPromptNow() {
    final h = _pty;
    if (h == null || _disposed) return;
    final fg = TerbianCore.instance.foreground(h.fd);
    var shell = settings.shell;
    if (shell.isEmpty) shell = Platform.environment['SHELL'] ?? '';
    final base = shell.split('/').last;
    if (fg != null && fg != base) return;
    final cmd =
        PromptStyle.applyCommand(PromptStyle.byId(settings.promptId), base);
    if (cmd == null) return;
    sendRaw('$cmd\r');
  }

  void _refreshTitle() {
    final h = _pty;
    if (h == null || _disposed) return;
    final core = TerbianCore.instance;
    final dir = core.cwd(h.pid);
    final fg = core.foreground(h.fd);
    cwd = dir ?? cwd;
    final home = Platform.environment['HOME'] ?? '';
    String folder = 'Terminal';
    if (dir != null && dir.isNotEmpty) {
      if (dir == home) {
        folder = '~';
      } else if (dir == '/') {
        folder = '/';
      } else {
        folder = dir.split('/').where((e) => e.isNotEmpty).last;
      }
    }
    final busy = fg != null && !_isShellName(fg);
    final next = busy ? '$fg · $folder' : folder;
    if (next != _autoTitle) {
      _autoTitle = next;
      notifyListeners();
    }
  }

  String get oscTitle => _oscTitle;

  void rename(String? value) {
    customTitle = (value == null || value.trim().isEmpty) ? null : value.trim();
    notifyListeners();
  }

  Future<void> dispose0() async {
    if (_disposed) return;
    _disposed = true;
    _poll?.cancel();
    _hintTimer?.cancel();
    _outputTimer?.cancel();
    _outputTimer = null;
    _pendingOutput.clear();
    await _reader?.stop();
    final h = _pty;
    if (h != null) TerbianCore.instance.close(h.fd, h.pid);
    _pty = null;
    focusNode.dispose();
    scroll.dispose();
    output.dispose();
    bell.dispose();
    hint.dispose();
    ctrlArmed.dispose();
    altArmed.dispose();
    super.dispose();
  }
}
