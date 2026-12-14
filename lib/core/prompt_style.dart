import 'dart:io';

import 'settings.dart';

class PromptStyle {
  const PromptStyle(this.id, this.label, this.bashLine,
      [this.zshLine, this.fishScript]);

  final String id;
  final String label;
  final String? bashLine;
  final String? zshLine;
  final String? fishScript;

  static const system = PromptStyle('system', 'System', null);

  static const kali = PromptStyle(
    'kali',
    'Kali',
    r'''PS1='\[\e[34m\]┌──(\[\e[1;34m\]\u@\h\[\e[0;34m\])-[\[\e[0m\]\w\[\e[34m\]]\n└─\[\e[1;34m\]\$ \[\e[0m\]' ''',
    r'''PROMPT=$'%F{blue}┌──(%B%n@%m%b%F{blue})-[%f%~%F{blue}]\n└─%B%#%b%f ' ''',
    r'''
function fish_prompt
    set_color blue; echo -n '┌──('
    set_color -o blue; echo -n (whoami)@(prompt_hostname)
    set_color normal; set_color blue; echo -n ')-['
    set_color normal; echo -n (prompt_pwd)
    set_color blue; echo ']'
    echo -n '└─'
    set_color -o blue; echo -n '$ '
    set_color normal
end
''',
  );

  static const rounded = PromptStyle(
    'rounded',
    'Rounded',
    r'''PS1='\[\e[35m\]╭─\[\e[1;36m\]\u\[\e[0;90m\]@\[\e[1;32m\]\h\[\e[0m\] \[\e[33m\]\w\n\[\e[35m\]╰─\[\e[1;35m\]❯ \[\e[0m\]' ''',
    r'''PROMPT=$'%F{magenta}╭─%B%F{cyan}%n%b%F{8}@%B%F{green}%m%b%f %F{yellow}%~\n%F{magenta}╰─%B❯%b%f ' ''',
    r'''
function fish_prompt
    set_color magenta; echo -n '╭─'
    set_color -o cyan; echo -n (whoami)
    set_color normal; set_color brblack; echo -n '@'
    set_color -o green; echo -n (prompt_hostname)
    set_color normal; echo -n ' '
    set_color yellow; echo (prompt_pwd)
    set_color magenta; echo -n '╰─'
    set_color -o magenta; echo -n '❯ '
    set_color normal
end
''',
  );

  static const arrow = PromptStyle(
    'arrow',
    'Arrow',
    r'''PS1='\[\e[1;32m\]➜ \[\e[1;36m\]\w \[\e[0m\]' ''',
    r'''PROMPT=$'%B%F{green}➜ %F{cyan}%~ %b%f' ''',
    r'''
function fish_prompt
    set_color -o green; echo -n '➜ '
    set_color -o cyan; echo -n (prompt_pwd)' '
    set_color normal
end
''',
  );

  static const all = [kali, rounded, arrow, system];

  static PromptStyle byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return kali;
  }

  static String get _dir => AppSettings.configDir();

  static String? writeRcFile(PromptStyle style) {
    final bashLine = style.bashLine;
    if (bashLine == null) return null;
    try {
      final dir = Directory(_dir);
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final bashrc = File('${dir.path}/prompt.bashrc');
      bashrc.writeAsStringSync(
        '[ -r /etc/profile ] && . /etc/profile\n'
        '[ -r "\$HOME/.bashrc" ] && . "\$HOME/.bashrc"\n'
        '$bashLine\n',
      );

      final zsh = style.zshLine ?? '';
      final zdir = Directory('${dir.path}/zdotdir')
        ..createSync(recursive: true);
      File('${zdir.path}/.zshenv').writeAsStringSync(
        '[ -r "\$TERBIAN_USER_ZDOTDIR/.zshenv" ] && source "\$TERBIAN_USER_ZDOTDIR/.zshenv"\n',
      );
      File('${zdir.path}/.zprofile').writeAsStringSync(
        '[ -r "\$TERBIAN_USER_ZDOTDIR/.zprofile" ] && source "\$TERBIAN_USER_ZDOTDIR/.zprofile"\n',
      );
      File('${zdir.path}/.zshrc').writeAsStringSync(
        'export ZDOTDIR="\$TERBIAN_USER_ZDOTDIR"\n'
        '[ -r "\$ZDOTDIR/.zshrc" ] && source "\$ZDOTDIR/.zshrc"\n'
        '${_zshHook(zsh)}',
      );

      File('${dir.path}/prompt.fish').writeAsStringSync(style.fishScript ?? '');

      File('${dir.path}/prompt.apply.sh').writeAsStringSync('$bashLine\n');
      File('${dir.path}/prompt.apply.zsh').writeAsStringSync(_zshHook(zsh));
      return bashrc.path;
    } catch (_) {
      return null;
    }
  }

  static String _zshHook(String line) => '_terbian_prompt() { $line }\n'
      'autoload -Uz add-zsh-hook\n'
      'add-zsh-hook -d precmd _terbian_prompt 2>/dev/null\n'
      'add-zsh-hook precmd _terbian_prompt\n'
      '_terbian_prompt\n';

  static String? applyCommand(PromptStyle style, String shellBase) {
    if (style.bashLine == null) return null;
    final dir = _dir;
    switch (shellBase) {
      case 'bash':
        return " . '$dir/prompt.apply.sh'";
      case 'zsh':
        return " . '$dir/prompt.apply.zsh'";
      case 'fish':
        return " source '$dir/prompt.fish'";
    }
    return null;
  }
}
