import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

typedef _OpenC = Int32 Function(
    Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, Int32, Int32, Pointer<Int32>);
typedef _OpenD = int Function(
    Pointer<Utf8>, Pointer<Utf8>, Pointer<Utf8>, int, int, Pointer<Int32>);
typedef _ReadC = Int32 Function(Int32, Pointer<Uint8>, Int32, Int32);
typedef _ReadD = int Function(int, Pointer<Uint8>, int, int);
typedef _WriteC = Int32 Function(Int32, Pointer<Uint8>, Int32);
typedef _WriteD = int Function(int, Pointer<Uint8>, int);
typedef _ResizeC = Int32 Function(Int32, Int32, Int32);
typedef _ResizeD = int Function(int, int, int);
typedef _CloseC = Int32 Function(Int32, Int32);
typedef _CloseD = int Function(int, int);
typedef _AliveC = Int32 Function(Int32, Pointer<Int32>);
typedef _AliveD = int Function(int, Pointer<Int32>);
typedef _StrOutC = Int32 Function(Int32, Pointer<Utf8>, Int32);
typedef _StrOutD = int Function(int, Pointer<Utf8>, int);
typedef _InfoC = Int32 Function(Pointer<Utf8>, Int32);
typedef _InfoD = int Function(Pointer<Utf8>, int);
typedef _ExistsC = Int32 Function(Pointer<Utf8>);
typedef _ExistsD = int Function(Pointer<Utf8>);

class PtyHandle {
  PtyHandle(this.fd, this.pid);
  final int fd;
  final int pid;
}

class TerbianCore {
  TerbianCore._(DynamicLibrary lib)
      : _open = lib.lookupFunction<_OpenC, _OpenD>('tb_pty_open'),
        _read = lib.lookupFunction<_ReadC, _ReadD>('tb_pty_read'),
        _write = lib.lookupFunction<_WriteC, _WriteD>('tb_pty_write'),
        _resize = lib.lookupFunction<_ResizeC, _ResizeD>('tb_pty_resize'),
        _close = lib.lookupFunction<_CloseC, _CloseD>('tb_pty_close'),
        _alive = lib.lookupFunction<_AliveC, _AliveD>('tb_pty_alive'),
        _cwd = lib.lookupFunction<_StrOutC, _StrOutD>('tb_pty_cwd'),
        _fg = lib.lookupFunction<_StrOutC, _StrOutD>('tb_pty_foreground'),
        _info = lib.lookupFunction<_InfoC, _InfoD>('tb_system_info'),
        _exists = lib.lookupFunction<_ExistsC, _ExistsD>('tb_command_exists');

  static TerbianCore? _instance;

  static TerbianCore get instance => _instance ??= TerbianCore._(_load());

  static DynamicLibrary _load() {
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final candidates = <String>[
      '$exeDir/lib/libterbian_core.so',
      '$exeDir/libterbian_core.so',
      'libterbian_core.so',
      '${Directory.current.path}/native/build/libterbian_core.so',
    ];
    Object? lastError;
    for (final path in candidates) {
      try {
        return DynamicLibrary.open(path);
      } catch (e) {
        lastError = e;
      }
    }
    throw StateError('libterbian_core.so not found: $lastError');
  }

  final _OpenD _open;
  final _ReadD _read;
  final _WriteD _write;
  final _ResizeD _resize;
  final _CloseD _close;
  final _AliveD _alive;
  final _StrOutD _cwd;
  final _StrOutD _fg;
  final _InfoD _info;
  final _ExistsD _exists;

  PtyHandle? open({
    required String shell,
    required String rcFile,
    required String cwd,
    required int cols,
    required int rows,
  }) {
    final s = shell.toNativeUtf8();
    final r = rcFile.toNativeUtf8();
    final c = cwd.toNativeUtf8();
    final pid = calloc<Int32>();
    try {
      final fd = _open(s, r, c, cols, rows, pid);
      if (fd < 0) return null;
      return PtyHandle(fd, pid.value);
    } finally {
      calloc.free(s);
      calloc.free(r);
      calloc.free(c);
      calloc.free(pid);
    }
  }

  int read(int fd, Pointer<Uint8> buf, int cap, int timeoutMs) =>
      _read(fd, buf, cap, timeoutMs);

  int write(int fd, Uint8List data) {
    if (data.isEmpty) return 0;
    final p = calloc<Uint8>(data.length);
    try {
      p.asTypedList(data.length).setAll(0, data);
      return _write(fd, p, data.length);
    } finally {
      calloc.free(p);
    }
  }

  int resize(int fd, int cols, int rows) => _resize(fd, cols, rows);

  void close(int fd, int pid) => _close(fd, pid);

  int? exitCodeIfDead(int pid) {
    final code = calloc<Int32>();
    try {
      final alive = _alive(pid, code);
      return alive == 1 ? null : code.value;
    } finally {
      calloc.free(code);
    }
  }

  String? cwd(int pid) => _strOut((p, cap) => _cwd(pid, p, cap));

  String? foreground(int fd) => _strOut((p, cap) => _fg(fd, p, cap));

  String? _strOut(int Function(Pointer<Utf8>, int) call) {
    const cap = 512;
    final p = calloc<Uint8>(cap).cast<Utf8>();
    try {
      final n = call(p, cap);
      if (n <= 0) return null;
      return p.toDartString();
    } finally {
      calloc.free(p);
    }
  }

  Map<String, String> systemInfo() {
    const cap = 4096;
    final p = calloc<Uint8>(cap).cast<Utf8>();
    try {
      final n = _info(p, cap);
      if (n <= 0) return const {};
      final map = <String, String>{};
      for (final line in p.toDartString().split('\n')) {
        final i = line.indexOf('=');
        if (i > 0) map[line.substring(0, i)] = line.substring(i + 1);
      }
      return map;
    } finally {
      calloc.free(p);
    }
  }

  bool commandExists(String name) {
    final p = name.toNativeUtf8();
    try {
      return _exists(p) == 1;
    } finally {
      calloc.free(p);
    }
  }
}

class PtyReader {
  PtyReader._(this._isolate, this._exit, this._port);

  final Isolate _isolate;
  final ReceivePort _exit;
  final ReceivePort _port;
  SendPort? _control;
  final _stopped = Completer<void>();

  static Future<PtyReader> start({
    required int fd,
    required void Function(Uint8List data) onData,
    required void Function() onEof,
  }) async {
    final port = ReceivePort();
    final exit = ReceivePort();
    final isolate = await Isolate.spawn<List<Object>>(
      _readerMain,
      [port.sendPort, fd],
      onExit: exit.sendPort,
    );
    final reader = PtyReader._(isolate, exit, port);
    exit.listen((_) {
      if (!reader._stopped.isCompleted) reader._stopped.complete();
    });
    port.listen((message) {
      if (message is SendPort) {
        reader._control = message;
      } else if (message is Uint8List) {
        onData(message);
      } else if (message == null) {
        onEof();
      }
    });
    return reader;
  }

  Future<void> stop() async {
    _control?.send(true);
    await _stopped.future.timeout(const Duration(milliseconds: 400),
        onTimeout: () {
      _isolate.kill(priority: Isolate.immediate);
    });
    _port.close();
    _exit.close();
  }
}

Future<void> _readerMain(List<Object> args) async {
  final out = args[0] as SendPort;
  final fd = args[1] as int;
  final control = ReceivePort();
  out.send(control.sendPort);
  var stop = false;
  control.listen((_) => stop = true);
  final core = TerbianCore.instance;
  const cap = 64 * 1024;
  final buf = calloc<Uint8>(cap);
  try {
    while (!stop) {
      final n = core.read(fd, buf, cap, 40);
      if (n < 0) {
        out.send(null);
        break;
      }
      if (n > 0) out.send(Uint8List.fromList(buf.asTypedList(n)));
      await Future<void>.delayed(Duration.zero);
    }
  } finally {
    calloc.free(buf);
    control.close();
  }
}
