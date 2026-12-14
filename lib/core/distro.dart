import 'native.dart';

enum PkgManager {
  apt,
  dnf,
  yum,
  pacman,
  zypper,
  apk,
  xbps,
  emerge,
  eopkg,
  nix,
  unknown
}

enum PkgOp {
  refresh,
  upgrade,
  install,
  remove,
  search,
  info,
  cleanup,
  list,
  owner,
  provides
}

class _Ops {
  const _Ops({
    this.refresh,
    this.upgrade,
    this.install,
    this.remove,
    this.search,
    this.info,
    this.cleanup,
    this.list,
    this.owner,
    this.provides,
    this.root = true,
  });

  final String? refresh;
  final String? upgrade;
  final String? install;
  final String? remove;
  final String? search;
  final String? info;
  final String? cleanup;
  final String? list;
  final String? owner;
  final String? provides;
  final bool root;
}

const _table = <PkgManager, _Ops>{
  PkgManager.apt: _Ops(
    refresh: 'apt update',
    upgrade: 'apt update && apt full-upgrade',
    install: 'apt install {package}',
    remove: 'apt remove {package}',
    search: 'apt search {package}',
    info: 'apt show {package}',
    cleanup: 'apt autoremove && apt clean',
    list: 'apt list --installed',
    owner: 'dpkg -S {path}',
    provides: 'apt-file search {file}',
  ),
  PkgManager.dnf: _Ops(
    refresh: 'dnf makecache',
    upgrade: 'dnf upgrade --refresh',
    install: 'dnf install {package}',
    remove: 'dnf remove {package}',
    search: 'dnf search {package}',
    info: 'dnf info {package}',
    cleanup: 'dnf autoremove && dnf clean all',
    list: 'dnf list installed',
    owner: 'rpm -qf {path}',
    provides: "dnf provides '*/{file}'",
  ),
  PkgManager.yum: _Ops(
    refresh: 'yum makecache',
    upgrade: 'yum update',
    install: 'yum install {package}',
    remove: 'yum remove {package}',
    search: 'yum search {package}',
    info: 'yum info {package}',
    cleanup: 'yum autoremove && yum clean all',
    list: 'yum list installed',
    owner: 'rpm -qf {path}',
    provides: "yum provides '*/{file}'",
  ),
  PkgManager.pacman: _Ops(
    upgrade: 'pacman -Syu',
    install: 'pacman -S {package}',
    remove: 'pacman -Rns {package}',
    search: 'pacman -Ss {package}',
    info: 'pacman -Si {package}',
    cleanup: 'pacman -Sc',
    list: 'pacman -Q',
    owner: 'pacman -Qo {path}',
    provides: 'pacman -F {file}',
  ),
  PkgManager.zypper: _Ops(
    refresh: 'zypper refresh',
    upgrade: 'zypper update',
    install: 'zypper install {package}',
    remove: 'zypper remove {package}',
    search: 'zypper search {package}',
    info: 'zypper info {package}',
    cleanup: 'zypper clean --all',
    list: 'zypper search --installed-only',
    owner: 'rpm -qf {path}',
    provides: 'zypper what-provides {file}',
  ),
  PkgManager.apk: _Ops(
    refresh: 'apk update',
    upgrade: 'apk update && apk upgrade',
    install: 'apk add {package}',
    remove: 'apk del {package}',
    search: 'apk search {package}',
    info: 'apk info {package}',
    cleanup: 'apk cache clean',
    list: 'apk info',
    owner: 'apk info --who-owns {path}',
    provides: 'apk search {file}',
  ),
  PkgManager.xbps: _Ops(
    refresh: 'xbps-install -S',
    upgrade: 'xbps-install -Su',
    install: 'xbps-install {package}',
    remove: 'xbps-remove {package}',
    search: 'xbps-query -Rs {package}',
    info: 'xbps-query -R {package}',
    cleanup: 'xbps-remove -O && xbps-remove -o',
    list: 'xbps-query -l',
    owner: 'xbps-query -o {path}',
    provides: 'xlocate {file}',
  ),
  PkgManager.emerge: _Ops(
    refresh: 'emerge --sync',
    upgrade: 'emerge --update --deep --newuse @world',
    install: 'emerge {package}',
    remove: 'emerge --deselect {package}',
    search: 'emerge --search {package}',
    info: 'emerge --pretend --verbose {package}',
    cleanup: 'emerge --depclean',
    list: 'qlist -I',
    owner: 'qfile {path}',
    provides: 'e-file {file}',
  ),
  PkgManager.eopkg: _Ops(
    refresh: 'eopkg update-repo',
    upgrade: 'eopkg upgrade',
    install: 'eopkg install {package}',
    remove: 'eopkg remove {package}',
    search: 'eopkg search {package}',
    info: 'eopkg info {package}',
    cleanup: 'eopkg delete-cache',
    list: 'eopkg list-installed',
    owner: 'eopkg search-file {path}',
    provides: 'eopkg search-file {file}',
  ),
  PkgManager.nix: _Ops(
    refresh: 'nix-channel --update',
    upgrade: 'nix-env --upgrade',
    install: 'nix-env -iA nixpkgs.{package}',
    remove: 'nix-env --uninstall {package}',
    search: 'nix search nixpkgs {package}',
    info: 'nix-env -qa --description {package}',
    cleanup: 'nix-collect-garbage -d',
    list: 'nix-env -q',
    root: false,
  ),
};

const _readOnly = {
  PkgOp.search,
  PkgOp.info,
  PkgOp.list,
  PkgOp.owner,
  PkgOp.provides
};

class DistroInfo {
  DistroInfo._(this.raw);

  final Map<String, String> raw;

  static DistroInfo detect() => DistroInfo._(TerbianCore.instance.systemInfo());

  String get id => raw['id'] ?? '';
  String get idLike => raw['id_like'] ?? '';
  String get name => (raw['name'] ?? '').isEmpty ? 'Linux' : raw['name']!;
  String get version => raw['version'] ?? '';
  String get kernel => raw['kernel'] ?? '';
  String get arch => raw['arch'] ?? '';
  String get init => raw['init'] ?? '';
  String get desktop => raw['desktop'] ?? '';
  String get aurHelper => raw['aur'] ?? '';
  bool get hasFlatpak => raw['flatpak'] == '1';
  bool get hasSnap => raw['snap'] == '1';
  bool get isSystemd => init == 'systemd';
  bool get isRoot => raw['uid'] == '0';

  PkgManager get pkg {
    switch (raw['pkg']) {
      case 'apt':
        return PkgManager.apt;
      case 'dnf':
        return PkgManager.dnf;
      case 'yum':
        return PkgManager.yum;
      case 'pacman':
        return PkgManager.pacman;
      case 'zypper':
        return PkgManager.zypper;
      case 'apk':
        return PkgManager.apk;
      case 'xbps':
        return PkgManager.xbps;
      case 'emerge':
        return PkgManager.emerge;
      case 'eopkg':
        return PkgManager.eopkg;
      case 'nix':
        return PkgManager.nix;
    }
    return PkgManager.unknown;
  }

  String get priv {
    final p = raw['priv'] ?? '';
    if (p == 'root' || p.isEmpty) return '';
    if (p == 'pkexec') return 'pkexec ';
    return '$p ';
  }

  String get emblemId {
    final ids = '$id $idLike';
    bool has(String s) => ids.split(' ').contains(s);
    if (has('kali')) return 'kali';
    if (has('blackarch')) return 'blackarch';
    if (has('ubuntu')) return 'ubuntu';
    if (has('arch') || has('manjaro') || has('endeavouros') || has('cachyos')) {
      return 'arch';
    }
    if (has('debian')) return 'debian';
    if (has('fedora') ||
        has('rhel') ||
        has('centos') ||
        has('rocky') ||
        has('almalinux')) {
      return 'redhat';
    }
    if (id == 'freebsd') return 'freebsd';
    return 'none';
  }

  bool supports(PkgOp op) {
    final ops = _table[pkg];
    if (ops == null) return false;
    return _template(ops, op) != null;
  }

  String? command(PkgOp op, [Map<String, String> args = const {}]) {
    final ops = _table[pkg];
    if (ops == null) return null;
    final t = _template(ops, op);
    if (t == null) return null;
    var out = t;
    args.forEach((k, v) => out = out.replaceAll('{$k}', v));
    if (!ops.root || _readOnly.contains(op) || priv.isEmpty) return out;
    if (out.contains('&&')) {
      return out.split('&&').map((p) => '$priv${p.trim()}').join(' && ');
    }
    return '$priv$out';
  }

  String? _template(_Ops o, PkgOp op) {
    switch (op) {
      case PkgOp.refresh:
        return o.refresh;
      case PkgOp.upgrade:
        return o.upgrade;
      case PkgOp.install:
        return o.install;
      case PkgOp.remove:
        return o.remove;
      case PkgOp.search:
        return o.search;
      case PkgOp.info:
        return o.info;
      case PkgOp.cleanup:
        return o.cleanup;
      case PkgOp.list:
        return o.list;
      case PkgOp.owner:
        return o.owner;
      case PkgOp.provides:
        return o.provides;
    }
  }

  String rootWrap(String command) {
    if (isRoot) return command;
    final escaped = command.replaceAll("'", r"'\''");
    return "su -c '$escaped'";
  }
}
