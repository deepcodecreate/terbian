import 'distro.dart';

class HintAction {
  const HintAction(this.label, this.command, {this.run = false});

  final String label;
  final String command;
  final bool run;
}

class Hint {
  const Hint({
    required this.id,
    required this.title,
    required this.body,
    this.actions = const [],
    this.key = '',
  });

  final String id;
  final String title;
  final String body;
  final List<HintAction> actions;
  final String key;

  String get fingerprint => '$id|$key';
}

class _Rule {
  const _Rule(this.pattern, this.build);

  final RegExp pattern;
  final Hint? Function(RegExpMatch m, DistroInfo d) build;
}

class ErrorHints {
  static final _ansi = RegExp(
    r'\x1B\[[0-9;?]*[ -/]*[@-~]|\x1B\][^\x07\x1B]*(?:\x07|\x1B\\)|\x1B[()][A-Za-z0-9]|\r',
  );

  static String strip(String s) => s.replaceAll(_ansi, '');

  static Hint? analyze(String raw, DistroInfo d) {
    final text = strip(raw);
    Hint? best;
    int bestEnd = -1;
    for (final rule in _rules) {
      RegExpMatch? last;
      for (final m in rule.pattern.allMatches(text)) {
        last = m;
      }
      if (last == null || last.end < bestEnd) continue;
      final hint = rule.build(last, d);
      if (hint != null) {
        best = hint;
        bestEnd = last.end;
      }
    }
    return best;
  }

  static String _q(String s) => s.contains(RegExp(r'[^\w@%+=:,./-]'))
      ? "'${s.replaceAll("'", r"'\''")}'"
      : s;

  static List<HintAction> _searchAndInstall(DistroInfo d, String name,
      {bool lib = false}) {
    final out = <HintAction>[];
    final search = lib
        ? d.command(PkgOp.provides, {'file': name})
        : d.command(PkgOp.search, {'package': name});
    if (search != null) out.add(HintAction('Search for it', search, run: true));
    if (!lib) {
      final install = d.command(PkgOp.install, {'package': name});
      if (install != null) out.add(HintAction('Install “$name”', install));
    }
    return out;
  }

  static final List<_Rule> _rules = [
    _Rule(
      RegExp(
        r"(?:(?:ba|z|da|)sh: (?:line \d+: )?|^)([^\s:/]+): (?:command )?not found"
        r"|zsh: command not found: (\S+)"
        r"|fish: Unknown command: (\S+)"
        r"|Command '([^']+)' not found",
        multiLine: true,
      ),
      (m, d) {
        final name =
            (m.group(1) ?? m.group(2) ?? m.group(3) ?? m.group(4) ?? '').trim();
        if (name.isEmpty) return null;
        if (name == 'sudo') {
          final install = d.command(PkgOp.install, {'package': 'sudo'});
          if (install == null) return null;
          final bare = install.replaceFirst(d.priv, '');
          return Hint(
            id: 'no-sudo',
            key: name,
            title: 'sudo is not installed',
            body:
                'This system has no sudo. Install it as root, then add your user to the sudo group.',
            actions: [HintAction('Install sudo as root', d.rootWrap(bare))],
          );
        }
        return Hint(
          id: 'not-found',
          key: name,
          title: '“$name” is not installed',
          body:
              'The command was not found. If it is a package, you can search for it or install it. '
              'If you meant a script in this folder, run it as ./$name.',
          actions: _searchAndInstall(d, name),
        );
      },
    ),
    _Rule(
      RegExp(r'(?:bash|zsh|sh): (?:line \d+: )?(\S+): Permission denied'),
      (m, d) {
        final target = m.group(1)!;
        final isPath = target.contains('/');
        return Hint(
          id: 'exec-denied',
          key: target,
          title: 'Cannot run “$target”',
          body: isPath
              ? 'The file exists but is not executable. Mark it executable, or run it with its interpreter.'
              : 'Your user is not allowed to do this. Try again with administrator rights.',
          actions: [
            if (isPath) HintAction('chmod +x', 'chmod +x ${_q(target)}'),
            HintAction('Repeat with sudo', 'sudo !!'),
          ],
        );
      },
    ),
    _Rule(
      RegExp(
          r'(?:cannot|Cannot|can.t|failed to)[^\n]*: Permission denied|Permission denied(?!\s*\((?:publickey|keyboard))(?![^\n]*docker)'),
      (m, d) {
        final line = m.group(0)!;
        if (line.contains('publickey')) return null;
        return const Hint(
          id: 'denied',
          title: 'Permission denied',
          body:
              'This action needs more rights. Repeat it with sudo, or change the owner of the target '
              'if it should belong to you.',
          actions: [HintAction('Repeat with sudo', 'sudo !!')],
        );
      },
    ),
    _Rule(
      RegExp(
          r'Could not get lock (\S+)|Unable to acquire the dpkg frontend lock|Waiting for cache lock'),
      (m, d) => Hint(
        id: 'apt-lock',
        title: 'Another package task is running',
        body:
            'apt or dpkg is locked by another process (an update, the software center or unattended upgrades). '
            'Wait for it to finish. Do not delete lock files while it is running.',
        actions: const [
          HintAction('Show who holds it',
              r'ps -eo pid,etime,cmd | grep -E "[a]pt|[d]pkg|[u]nattended"',
              run: true),
        ],
      ),
    ),
    _Rule(
      RegExp(r"dpkg was interrupted"),
      (m, d) => const Hint(
        id: 'dpkg-interrupted',
        title: 'dpkg was interrupted',
        body:
            'A previous installation did not finish. Let dpkg complete the pending configuration.',
        actions: [
          HintAction('Run dpkg --configure', 'sudo dpkg --configure -a')
        ],
      ),
    ),
    _Rule(
      RegExp(r'E: Unable to locate package (\S+)'),
      (m, d) {
        final name = m.group(1)!;
        return Hint(
          id: 'apt-unlocated',
          key: name,
          title: 'Package “$name” was not found',
          body:
              'The name may be misspelled, the package index may be old, or the repository that has it '
              'is not enabled (for example universe or contrib).',
          actions: [
            HintAction('Refresh index', 'sudo apt update', run: true),
            HintAction('Search similar names', 'apt search ${_q(name)}',
                run: true),
          ],
        );
      },
    ),
    _Rule(
      RegExp(r"E: Package '(\S+)' has no installation candidate"),
      (m, d) => Hint(
        id: 'apt-no-candidate',
        key: m.group(1)!,
        title: 'No installable version of “${m.group(1)}”',
        body:
            'The package is known but not available from your enabled repositories. It may have been renamed '
            'or needs another repository.',
        actions: [
          HintAction('Search similar names', 'apt search ${_q(m.group(1)!)}',
              run: true)
        ],
      ),
    ),
    _Rule(
      RegExp(
          r'unmet dependencies|held broken packages|E: Unable to correct problems'),
      (m, d) => const Hint(
        id: 'apt-broken',
        title: 'Broken dependencies',
        body:
            'Some packages need others that are missing or conflicting. Let apt try to repair them.',
        actions: [
          HintAction('Fix broken install', 'sudo apt --fix-broken install')
        ],
      ),
    ),
    _Rule(
      RegExp(r'NO_PUBKEY ([0-9A-Fa-f]{8,})'),
      (m, d) {
        final key = m.group(1)!;
        return Hint(
          id: 'apt-pubkey',
          key: key,
          title: 'Repository key is missing',
          body:
              'apt cannot verify a repository because its signing key $key is not installed. Prefer the '
              'vendor’s own instructions for adding their key; the command below fetches it manually.',
          actions: [
            HintAction(
              'Fetch key $key',
              'gpg --keyserver keyserver.ubuntu.com --recv-keys $key && '
                  'gpg --export $key | sudo tee /etc/apt/trusted.gpg.d/$key.gpg >/dev/null',
            ),
            const HintAction('Refresh index', 'sudo apt update'),
          ],
        );
      },
    ),
    _Rule(
      RegExp(
          r'E: Failed to fetch [^\n]*(?:404|403|Temporary failure|Could not resolve)|does not have a Release file'),
      (m, d) => const Hint(
        id: 'apt-fetch',
        title: 'A repository could not be reached',
        body:
            'Either you are offline, the mirror dropped this release, or the repository is dead. '
            'Check the network first, then disable or replace the failing source.',
        actions: [
          HintAction('Test connection', 'ping -c 3 1.1.1.1', run: true),
          HintAction('Refresh index', 'sudo apt update'),
          HintAction('List sources',
              'grep -rhv "^#" /etc/apt/sources.list /etc/apt/sources.list.d/ | grep .',
              run: true),
        ],
      ),
    ),
    _Rule(
      RegExp(r'unable to lock database|db\.lck'),
      (m, d) => const Hint(
        id: 'pacman-lock',
        title: 'pacman database is locked',
        body:
            'Another pacman is running or one was killed. Check that none is running before removing the lock.',
        actions: [
          HintAction('Is pacman running?', 'pgrep -a pacman', run: true),
          HintAction('Remove stale lock', 'sudo rm /var/lib/pacman/db.lck'),
        ],
      ),
    ),
    _Rule(
      RegExp(
          r'invalid or corrupted package \(PGP signature\)|signature from [^\n]* is (?:unknown trust|invalid)|could not be looked up remotely'),
      (m, d) => const Hint(
        id: 'pacman-keys',
        title: 'Package signatures cannot be verified',
        body:
            'The keyring is out of date. Refresh the Arch keyring, then upgrade again.',
        actions: [
          HintAction('Update keyring',
              'sudo pacman -Sy archlinux-keyring && sudo pacman -Su')
        ],
      ),
    ),
    _Rule(
      RegExp(r'error: target not found: (\S+)'),
      (m, d) {
        final name = m.group(1)!;
        return Hint(
          id: 'pacman-target',
          key: name,
          title: 'Package “$name” is not in the repositories',
          body:
              'The name may be wrong, the database may be old, or it may only exist in the AUR.',
          actions: [
            HintAction('Search repositories', 'pacman -Ss ${_q(name)}',
                run: true),
            HintAction('Find by file name', 'pacman -F ${_q(name)}', run: true),
            if (d.aurHelper.isNotEmpty)
              HintAction('Search AUR', '${d.aurHelper} -Ss ${_q(name)}',
                  run: true),
            const HintAction('Upgrade system', 'sudo pacman -Syu'),
          ],
        );
      },
    ),
    _Rule(
      RegExp(r'conflicting files|exists in filesystem'),
      (m, d) => const Hint(
        id: 'pacman-conflict',
        title: 'File conflict during install',
        body:
            'Files from this package already exist and belong to something else. Find the owner with '
            '“pacman -Qo <file>” before deciding. Avoid --overwrite unless you know the file is safe to replace.',
      ),
    ),
    _Rule(
      RegExp(
          r'Failed to download metadata|Cannot download repomd\.xml|Failed to synchronize cache'),
      (m, d) => HintFor.dnfMetadata(d),
    ),
    _Rule(
      RegExp(
          r'holding the yum lock|Waiting for process with pid \d+ to finish'),
      (m, d) => const Hint(
        id: 'rpm-lock',
        title: 'Another package task is running',
        body: 'dnf or yum is locked by another process. Wait for it to finish.',
        actions: [
          HintAction('Show who holds it',
              'ps -eo pid,etime,cmd | grep -E "[d]nf|[y]um|[P]ackageKit"',
              run: true)
        ],
      ),
    ),
    _Rule(
      RegExp(r'No match for argument: (\S+)'),
      (m, d) {
        final name = m.group(1)!;
        return Hint(
          id: 'dnf-nomatch',
          key: name,
          title: 'No package matches “$name”',
          body:
              'Try a search, or find which package ships a file or command with that name.',
          actions: [
            HintAction('Search', 'dnf search ${_q(name)}', run: true),
            HintAction('Who provides it?',
                "dnf provides '*/${name.replaceAll("'", '')}'",
                run: true),
          ],
        );
      },
    ),
    _Rule(
      RegExp(r'System management is locked'),
      (m, d) => const Hint(
        id: 'zypper-lock',
        title: 'zypper is locked',
        body:
            'Another zypper or the software updater holds the lock. Close it or wait.',
        actions: [
          HintAction('Show who holds it',
              'ps -eo pid,etime,cmd | grep -E "[z]ypper|[P]ackageKit"',
              run: true)
        ],
      ),
    ),
    _Rule(
      RegExp(r'ERROR: unable to select packages|ERROR: (\S+): No such package'),
      (m, d) => const Hint(
        id: 'apk-select',
        title: 'apk cannot find that package',
        body:
            'Refresh the index and check that the community repository is enabled in /etc/apk/repositories.',
        actions: [HintAction('Refresh index', 'sudo apk update', run: true)],
      ),
    ),
    _Rule(
      RegExp(r'No space left on device'),
      (m, d) {
        final cleanup = d.command(PkgOp.cleanup);
        return Hint(
          id: 'no-space',
          title: 'The disk is full',
          body:
              'Find what is using the space first, then clean package caches and logs.',
          actions: [
            const HintAction('Disk usage', 'df -h', run: true),
            const HintAction('Biggest folders in home',
                r'du -xh --max-depth=1 ~ 2>/dev/null | sort -h | tail -15',
                run: true),
            if (cleanup != null) HintAction('Clean package caches', cleanup),
            if (d.isSystemd)
              HintAction(
                  'Trim journal', '${d.priv}journalctl --vacuum-size=200M'),
          ],
        );
      },
    ),
    _Rule(
      RegExp(
          r'Temporary failure in name resolution|Could not resolve host|Name or service not known|Network is unreachable'),
      (m, d) => Hint(
        id: 'network',
        title: 'The network or DNS is not working',
        body:
            'The name could not be resolved. Check that you are connected and that DNS answers.',
        actions: [
          const HintAction('Ping an IP', 'ping -c 3 1.1.1.1', run: true),
          const HintAction('Addresses', 'ip -br address', run: true),
          const HintAction('DNS servers', 'cat /etc/resolv.conf', run: true),
        ],
      ),
    ),
    _Rule(
      RegExp(r'externally-managed-environment'),
      (m, d) => const Hint(
        id: 'pep668',
        title: 'Python protects the system packages',
        body:
            'This distribution blocks pip from changing system Python (PEP 668). Use a virtual environment for '
            'libraries, or pipx for command line tools.',
        actions: [
          HintAction('Create a virtual environment',
              'python3 -m venv .venv && . .venv/bin/activate'),
        ],
      ),
    ),
    _Rule(
      RegExp(r'Permission denied \(publickey'),
      (m, d) => const Hint(
        id: 'ssh-key',
        title: 'The server rejected your SSH key',
        body:
            'No key was accepted. List the keys you have loaded, create one if needed, and add the public key '
            'to the service.',
        actions: [
          HintAction('Loaded keys', 'ssh-add -l', run: true),
          HintAction('Create a key', 'ssh-keygen -t ed25519'),
          HintAction('Show public key', 'cat ~/.ssh/id_ed25519.pub', run: true),
        ],
      ),
    ),
    _Rule(
      RegExp(r'fatal: not a git repository'),
      (m, d) => const Hint(
        id: 'git-none',
        title: 'This folder is not a git repository',
        body:
            'You are outside a repository. Check where you are, or start one here.',
        actions: [
          HintAction('Where am I?', 'pwd', run: true),
          HintAction('Initialize here', 'git init'),
        ],
      ),
    ),
    _Rule(
      RegExp(r"detected dubious ownership in repository at '([^']+)'"),
      (m, d) => Hint(
        id: 'git-owner',
        key: m.group(1)!,
        title: 'git does not trust this folder',
        body:
            'The repository belongs to another user. If you trust it, mark it as safe.',
        actions: [
          HintAction('Mark as safe',
              "git config --global --add safe.directory '${m.group(1)}'")
        ],
      ),
    ),
    _Rule(
      RegExp(
          r'permission denied while trying to connect to the (?:Docker|docker) daemon socket'),
      (m, d) => const Hint(
        id: 'docker-group',
        title: 'Your user cannot use Docker',
        body:
            'Add your user to the docker group, then log out and in again. Until then, use sudo.',
        actions: [
          HintAction('Add me to docker group', r'sudo usermod -aG docker $USER')
        ],
      ),
    ),
    _Rule(
      RegExp(r'Cannot connect to the Docker daemon'),
      (m, d) => Hint(
        id: 'docker-down',
        title: 'The Docker service is not running',
        body: 'Start the daemon and make it start at boot if you want.',
        actions: [
          HintAction(
              'Start Docker',
              d.isSystemd
                  ? 'sudo systemctl start docker'
                  : 'sudo service docker start'),
        ],
      ),
    ),
    _Rule(
      RegExp(
          r'error while loading shared libraries: (\S+): cannot open shared object file'),
      (m, d) {
        final lib = m.group(1)!;
        final provides = d.command(PkgOp.provides, {'file': lib});
        return Hint(
          id: 'missing-lib',
          key: lib,
          title: 'Missing library $lib',
          body:
              'The program needs a library that is not installed. Find the package that provides it and install it.',
          actions: [
            if (provides != null)
              HintAction('Which package has it?', provides, run: true)
          ],
        );
      },
    ),
    _Rule(
      RegExp(r'(?:setlocale|Cannot set LC_\w+)[^\n]*No such file'),
      (m, d) => HintFor.locale(d),
    ),
    _Rule(
      RegExp(r'cannot open display|Can.t open display|Unable to init server'),
      (m, d) => const Hint(
        id: 'display',
        title: 'No graphical display available',
        body:
            'The program wants a window but no display is set (for example over SSH or in a container).',
        actions: [
          HintAction('Show display variables',
              r'echo "DISPLAY=$DISPLAY WAYLAND_DISPLAY=$WAYLAND_DISPLAY"',
              run: true)
        ],
      ),
    ),
    _Rule(
      RegExp(r'Read-only file system'),
      (m, d) => const Hint(
        id: 'read-only',
        title: 'The file system is read-only',
        body:
            'The disk was mounted read-only, often after an error. Check mount options and the kernel log.',
        actions: [
          HintAction('Read-only mounts', r"mount | grep -E '[(,]ro[,)]'",
              run: true),
        ],
      ),
    ),
    _Rule(
      RegExp(
          r'Failed to connect to bus|System has not been booted with systemd'),
      (m, d) => const Hint(
        id: 'no-systemd',
        title: 'systemd is not running here',
        body:
            'This environment (a container, chroot or WSL) has no systemd, so systemctl cannot work. '
            'Start the service directly or with the distribution’s own init tool.',
      ),
    ),
  ];
}

class HintFor {
  static Hint dnfMetadata(DistroInfo d) {
    final tool = d.pkg == PkgManager.yum ? 'yum' : 'dnf';
    return Hint(
      id: 'rpm-metadata',
      title: 'Repository metadata failed',
      body:
          'The package cache is stale or a mirror is unreachable. Clear it and rebuild.',
      actions: [
        HintAction(
            'Clean and rebuild', 'sudo $tool clean all && sudo $tool makecache')
      ],
    );
  }

  static Hint locale(DistroInfo d) {
    final isDebian = d.pkg == PkgManager.apt;
    return Hint(
      id: 'locale',
      title: 'The locale is not generated',
      body:
          'Your language setting points to a locale that is not built on this system.',
      actions: [
        HintAction(
          'Generate locales',
          isDebian ? 'sudo dpkg-reconfigure locales' : 'sudo locale-gen',
        ),
      ],
    );
  }
}
