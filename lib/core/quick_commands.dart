import 'distro.dart';
import 'native.dart';
import 'settings.dart';

class QuickItem {
  const QuickItem({
    required this.name,
    required this.command,
    this.autoRun = true,
    this.user = false,
  });

  final String name;
  final String command;
  final bool autoRun;
  final bool user;

  static final _placeholder = RegExp(r'\{(\w+)\}');

  List<String> get placeholders =>
      _placeholder.allMatches(command).map((m) => m.group(1)!).toSet().toList();

  String fill(Map<String, String> values) => command.replaceAllMapped(
        _placeholder,
        (m) => values[m.group(1)!] ?? m.group(0)!,
      );
}

class QuickGroup {
  const QuickGroup(this.title, this.items);

  final String title;
  final List<QuickItem> items;
}

class QuickCommands {
  static List<QuickItem> userItems(AppSettings s, DistroInfo d) {
    if (!s.hasQuickCommands) return defaultUserItems(d);
    return [
      for (final m in s.quickCommands)
        if ((m['name'] ?? '').isNotEmpty && (m['command'] ?? '').isNotEmpty)
          QuickItem(name: m['name']!, command: m['command']!, user: true),
    ];
  }

  static List<QuickItem> defaultUserItems(DistroInfo d) {
    final update = d.command(PkgOp.upgrade);
    return [
      if (update != null)
        QuickItem(name: 'Update packages', command: update, user: true),
      const QuickItem(name: 'Disk usage', command: 'df -h', user: true),
      const QuickItem(name: 'Memory', command: 'free -h', user: true),
      const QuickItem(name: 'System info', command: 'uname -a', user: true),
    ];
  }

  static void saveUserItems(AppSettings s, List<QuickItem> items) {
    s.quickCommands = [
      for (final i in items) {'name': i.name, 'command': i.command},
    ];
  }

  static List<QuickGroup> builtin(DistroInfo d) {
    final core = TerbianCore.instance;
    final groups = <QuickGroup>[];

    QuickItem? pkg(String name, PkgOp op, {bool autoRun = true}) {
      final cmd = d.command(op, {
        'package': '{package}',
        'path': '{path}',
        'file': '{file}',
      });
      if (cmd == null) return null;
      return QuickItem(name: name, command: cmd, autoRun: autoRun);
    }

    final packages = <QuickItem?>[
      pkg('Refresh package index', PkgOp.refresh),
      pkg('Upgrade the system', PkgOp.upgrade, autoRun: false),
      pkg('Install a package…', PkgOp.install, autoRun: false),
      pkg('Remove a package…', PkgOp.remove, autoRun: false),
      pkg('Search packages…', PkgOp.search),
      pkg('Package details…', PkgOp.info),
      pkg('Which package owns a file…', PkgOp.owner),
      pkg('Which package provides a file…', PkgOp.provides),
      pkg('Clean caches and orphans', PkgOp.cleanup, autoRun: false),
      pkg('List installed packages', PkgOp.list),
      if (d.pkg == PkgManager.apt)
        QuickItem(
          name: 'Fix broken packages',
          command: '${d.priv}apt --fix-broken install',
          autoRun: false,
        ),
      if (d.aurHelper.isNotEmpty)
        QuickItem(
            name: 'Update AUR packages',
            command: '${d.aurHelper} -Sua',
            autoRun: false),
      if (d.hasFlatpak) ...const [
        QuickItem(
            name: 'Flatpak: update', command: 'flatpak update', autoRun: false),
        QuickItem(name: 'Flatpak: list apps', command: 'flatpak list'),
      ],
      if (d.hasSnap) ...const [
        QuickItem(
            name: 'Snap: refresh', command: 'snap refresh', autoRun: false),
        QuickItem(name: 'Snap: list', command: 'snap list'),
      ],
    ].whereType<QuickItem>().toList();
    if (packages.isNotEmpty) {
      groups.add(QuickGroup(
          'Packages · ${d.pkg == PkgManager.unknown ? d.name : d.pkg.name}',
          packages));
    }

    groups.add(QuickGroup('System', [
      const QuickItem(name: 'System info', command: 'uname -a'),
      const QuickItem(name: 'OS release', command: 'cat /etc/os-release'),
      const QuickItem(
          name: 'Disk usage', command: 'df -hT -x tmpfs -x devtmpfs'),
      const QuickItem(
          name: 'Largest folders here',
          command: 'du -xh --max-depth=1 . 2>/dev/null | sort -h | tail -15'),
      const QuickItem(name: 'Memory', command: 'free -h'),
      const QuickItem(
          name: 'Top memory users', command: 'ps aux --sort=-%mem | head -12'),
      const QuickItem(
          name: 'Top CPU users', command: 'ps aux --sort=-%cpu | head -12'),
      const QuickItem(name: 'Uptime and load', command: 'uptime'),
      if (core.commandExists('lsblk'))
        const QuickItem(name: 'Block devices', command: 'lsblk -f'),
      if (core.commandExists('lscpu'))
        const QuickItem(name: 'CPU info', command: 'lscpu'),
      if (core.commandExists('sensors'))
        const QuickItem(name: 'Temperatures', command: 'sensors'),
      QuickItem(name: 'Kernel messages', command: '${d.priv}dmesg | tail -50'),
    ]));

    if (d.isSystemd) {
      groups.add(QuickGroup('Services', [
        const QuickItem(name: 'Failed services', command: 'systemctl --failed'),
        const QuickItem(
            name: 'Running services',
            command: 'systemctl list-units --type=service --state=running'),
        const QuickItem(
            name: 'Service status…', command: 'systemctl status {service}'),
        QuickItem(
            name: 'Restart a service…',
            command: '${d.priv}systemctl restart {service}',
            autoRun: false),
        QuickItem(
            name: 'Enable and start…',
            command: '${d.priv}systemctl enable --now {service}',
            autoRun: false),
        const QuickItem(
            name: 'Service logs…',
            command: 'journalctl -u {service} -e --no-pager'),
        const QuickItem(
            name: 'Errors this boot',
            command: 'journalctl -p 3 -xb --no-pager | tail -60'),
        QuickItem(
            name: 'Trim journal to 200 MB',
            command: '${d.priv}journalctl --vacuum-size=200M',
            autoRun: false),
      ]));
    }

    groups.add(QuickGroup('Network', [
      const QuickItem(name: 'IP addresses', command: 'ip -br address'),
      const QuickItem(name: 'Routes', command: 'ip route'),
      QuickItem(name: 'Listening ports', command: '${d.priv}ss -tulpn'),
      const QuickItem(name: 'Connectivity test', command: 'ping -c 4 1.1.1.1'),
      const QuickItem(name: 'DNS lookup…', command: 'getent hosts {host}'),
      if (core.commandExists('nmcli'))
        const QuickItem(
            name: 'Wi-Fi networks', command: 'nmcli device wifi list'),
      if (core.commandExists('resolvectl'))
        const QuickItem(name: 'DNS status', command: 'resolvectl status'),
    ]));

    groups.add(QuickGroup('Files and dev', [
      const QuickItem(
          name: 'Find a file…',
          command: 'find . -iname "*{name}*" 2>/dev/null'),
      const QuickItem(
          name: 'Search text here…',
          command: 'grep -rIn --exclude-dir=.git "{text}" .'),
      const QuickItem(
          name: 'Make executable…', command: 'chmod +x {file}', autoRun: false),
      if (core.commandExists('git'))
        const QuickItem(name: 'Git status', command: 'git status -sb'),
      if (core.commandExists('git'))
        const QuickItem(
            name: 'Git log', command: 'git log --oneline --graph -20'),
      if (core.commandExists('python3'))
        const QuickItem(
          name: 'Python virtual environment',
          command: 'python3 -m venv .venv && . .venv/bin/activate',
          autoRun: false,
        ),
      if (core.commandExists('docker'))
        const QuickItem(name: 'Docker containers', command: 'docker ps -a'),
    ]));

    return groups;
  }
}
