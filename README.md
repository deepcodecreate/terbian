<div align="center">
  <img src="assets/icon/terbian_icon.png" width="96" alt="Terbian icon" />
  <h1>TERBIAN</h1>
  <p><strong>A fast, sharp Linux terminal. No clutter. No compromises.</strong></p>

  <p>
    <a href="https://github.com/deepcodecreate/terbian/actions/workflows/packages.yml"><img alt="Build" src="https://github.com/deepcodecreate/terbian/actions/workflows/packages.yml/badge.svg?branch=main"></a>
    <a href="https://github.com/deepcodecreate/terbian/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/deepcodecreate/terbian?style=flat-square&color=3fb950"></a>
    <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-GPL--3.0--or--later-3fb950?style=flat-square"></a>
    <img alt="Platform" src="https://img.shields.io/badge/platform-Linux-3fb950?style=flat-square&logo=linux&logoColor=white">
    <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.27%2B-02569B?style=flat-square&logo=flutter&logoColor=white">
  </p>

  <p>
    <a href="#install">Install</a> ·
    <a href="#screenshots">Screenshots</a> ·
    <a href="#build-from-source">Build</a> ·
    <a href="#keyboard-shortcuts">Shortcuts</a> ·
    <a href="#license">License</a>
  </p>
</div>

---

Terbian is a native Linux terminal emulator built with Flutter and a compact C++ PTY core. It runs your real shell in a frameless, terminal-first window with flat panels, square corners, 1px borders and monospace labels. No web views, no Electron, no wasted space.

## Features

- **Native PTY sessions** — `forkpty`, shell detection and a safe fallback when the configured shell is missing.
- **Tabs that stay out of the way** — create, duplicate, rename and switch tabs without losing your flow.
- **Quick commands** — a fast command palette with distro-aware suggestions and custom commands with `{value}` placeholders.
- **Terminal themes** — 15 palettes, 3 prompt styles, custom fonts, cursor shapes, line height and inner padding.
- **Backgrounds and emblems** — images, fit modes, opacity, blur, darkening, and distro watermarks.
- **Smart hints** — detects missing commands and offers search or install actions without leaving the terminal.
- **Comfort features** — extra keys bar, visual bell, copy-on-select, scrollback, zoom and full keyboard navigation.
- **Frameless window** — Terbian draws its own titlebar and window controls, with sharp square everything.

## Screenshots

| Terminal | Settings |
|:---:|:---:|
| ![Terbian terminal](docs/terminal.png) | ![Terbian settings](docs/settings.png) |

## Install

Download the latest package for your architecture from [Releases](https://github.com/deepcodecreate/terbian/releases/latest). Supported architectures are **x86_64 / amd64** and **aarch64 / arm64**.

### Debian / Ubuntu

```bash
sudo apt install ./terbian_1.0.0-1_amd64.deb
```

For aarch64 use `terbian_1.0.0-1_arm64.deb`.

### Fedora / RHEL

```bash
sudo dnf install ./terbian-1.0.0-1.x86_64.rpm
```

For aarch64 use `terbian-1.0.0-1.aarch64.rpm`.

### Portable tarball

```bash
tar -xJf terbian-1.0.0-linux-x86_64.tar.xz
./terbian/terbian
```

The portable build still needs GTK 3 and GLib, which are present on essentially every Linux desktop.

## Build from source

Requirements: Flutter 3.27 or newer, `clang`, CMake, Ninja, `pkg-config`, GTK 3 development files and `liblzma-dev`.

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev
git clone https://github.com/deepcodecreate/terbian.git
cd terbian
./tool/setup.sh
flutter build linux --release
./build/linux/x64/release/bundle/terbian
```

Use a release build for real performance. Flutter debug builds on Linux are noticeably slower.

### Local packages

Packaging uses [nfpm](https://nfpm.goreleaser.com). Install `nfpm`, then:

```bash
flutter build linux --release
./tool/package.sh
```

Or point the script at a local binary:

```bash
NFPM_BIN=/path/to/nfpm ./tool/package.sh
```

Artifacts are written to `dist/`:

```text
terbian_1.0.0-1_<arch>.deb
terbian-1.0.0-1.<arch>.rpm
terbian-1.0.0-linux-<arch>.tar.xz
```

## Releases

Every push to `main`, pull request and manual workflow run builds both architectures and keeps the packages as workflow artifacts. Pushing a version tag publishes them as a GitHub Release with checksums:

```bash
git tag v1.0.0
git push origin main --tags
```

The tag must match the `version` in `pubspec.yaml` (for example `v1.0.0`). The release job uploads `.deb`, `.rpm`, `.tar.xz` and `SHA256SUMS` for x86_64 and aarch64.

## Keyboard shortcuts

| Keys | Action |
| --- | --- |
| `Ctrl+Shift+T` / `Ctrl+Shift+W` | New / close tab |
| `Ctrl+Shift+D` | Duplicate tab |
| `Ctrl+Tab`, `Ctrl+PgDn` / `Ctrl+PgUp` | Next / previous tab |
| `Alt+1..9` | Go to tab |
| `Ctrl+Shift+C` / `Ctrl+Shift+V` | Copy / paste |
| `Ctrl+Shift+P` | Quick commands |
| `Ctrl+,` | Settings |
| `Ctrl+=` / `Ctrl+-` / `Ctrl+0` | Zoom in / out / reset |
| Right click, middle click | Context menu, paste |

## Configuration

All options live in Settings and are stored in `~/.config/terbian/settings.json`. Themes, prompt style, fonts, backgrounds, emblems, extra keys, scrollback and appearance can be changed live.

## Project layout

```text
lib/        Flutter UI, terminal state and settings
native/     C++ PTY core and system helpers
linux/      GTK runner and frameless window setup
packaging/  nfpm config, desktop entry, AppStream metadata and icons
tool/       Setup, packaging and release helpers
```

## License

Terbian is free software licensed under the [GNU General Public License v3.0 or later](LICENSE).

Copyright (C) 2026 deepcodecreate.

## Credits

Built with [Flutter](https://flutter.dev), [xterm.dart](https://pub.dev/packages/xterm), [window_manager](https://pub.dev/packages/window_manager) and [nfpm](https://nfpm.goreleaser.com).
