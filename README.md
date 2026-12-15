<p align="center">
  <img src="assets/icons/app_icon-full.svg" width="128" alt="Remy'a Launcher icon">
</p>

<h1 align="center">Remy'a Launcher</h1>

<h3 align="center">A Material Design 3 Expressive launcher and clipboard manager for Hyprland</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="License">
</p>

<p align="center">
  <strong>English</strong> ·
  <a href="docs/README.zh-CN.md">简体中文</a> ·
  <a href="docs/README.zh-TW.md">繁體中文</a> ·
  <a href="docs/README.ru.md">Русский</a> ·
  <a href="docs/README.de.md">Deutsch</a> ·
  <a href="docs/README.es.md">Español</a> ·
  <a href="docs/README.ja.md">日本語</a>
</p>

A keyboard-first desktop launcher and clipboard manager for **Linux Hyprland**, built with **Flutter** and **Material Design 3 Expressive**, backed by modular **Rust** services. It brings application and window switching, local file search, browser history and bookmarks, clipboard history, calculation, and emoji and symbol lookup into a single fast overlay panel.

<!-- Insert showcase hero video here (using GitHub assets, local video will not show in GitHub README). -->

> [!WARNING]
> This software is currently in **Beta** and may contain bugs or instability. Features, behavior, CLI options, and configuration interfaces are still being refined and are subject to change.

## 🚀 Installation

### 1a. Arch Linux via AUR

Install the prebuilt package `remya-launcher-bin` (or build from source with `remya-launcher`) using your preferred AUR helper. It pulls in a compatible Remya Core automatically:

```bash
# paru
paru -S remya-launcher-bin

# or yay
yay -S remya-launcher-bin
```

### 1b. NixOS x86_64 via flake

Add the release flake to your NixOS flake inputs.

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.3.0/remya-launcher-0.3.0-nix-x86_64.tar.gz";
```

Add `inputs.remya-launcher.nixosModules.default` to your system's `modules` list and rebuild. The module installs Launcher together with its matching Remya Core `0.5.0`.

### 1c. Manual Arch Linux installation from the release archive (x86_64)

First install [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) or later and the runtime dependencies listed below. Download the Linux x86_64 release archive and `SHA256SUMS` from [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.3.0). Verify the archive and run the bundled `tool/install.py`.

```bash
# Runtime dependencies
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# Verify file checksum
sha256sum -c SHA256SUMS --ignore-missing

# Extract and install
tar --zstd -xf remya_launcher-0.3.0-linux-x86_64.tar.zst
cd remya_launcher-0.3.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland Configuration

Add the following keybindings to your Hyprland Lua configuration (e.g., `~/.config/hypr/hyprland.lua`) and adjust the executable path for your installation. Pressing and releasing either Super key toggles Launcher, and `Super+V` opens clipboard history:

```lua
local launcher = '"$HOME/.local/bin/remya_launcher"'
local toggle = hl.dsp.exec_cmd(launcher .. " --toggle")

for _, key in ipairs({ "SUPER_L", "SUPER_R" }) do
    hl.unbind("SUPER + " .. key)
    hl.bind(key, toggle, { release = true, description = "Remya: Toggle launcher" })
end

hl.bind("SUPER + V", hl.dsp.exec_cmd(launcher .. " --clipboard"),
    { description = "Remya: Open clipboard history" })
```

In Calculator, press `Ctrl+F` to choose a calculation type or return to automatic detection.

## ✨ Features

<p align="center">
  <img src="showcase/images/launcher-all.svg" alt="Remy'a Launcher unified search" width="100%">
</p>

- **Unified relevance search**: Ranks installed applications, open Hyprland windows, local files, and browser history and bookmarks together in one list, with shape-coded glyphs distinguishing each result kind.
- **Apps and windows**: Launches desktop applications with desktop actions, switches between open Hyprland windows, keeps frequent apps pinned, and learns from usage habits and query affinity.
- **Material Design 3 Expressive**: Shapes, typography, keyboard hints, and light/dark color schemes shared across the Remya suite through Remya Core.
- **Modular Rust backends**: Resident services keep app indexing and Wayland clipboard capture instant, while files, web, and calculator sidecars run on demand.

### Search Scopes &amp; Actions

<table>
  <tr>
    <td colspan="2" align="center" valign="top">
      <img src="showcase/images/launcher-files.svg" alt="Files scope with inline preview" width="100%">
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub><b>Files</b>: Search by name, path, or contents with parallel directory walks, Material Icon Theme icons, and inline file and folder previews, including SVG and raster images</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="showcase/images/launcher-calculator.svg" alt="Calculator scope reading one input as a date or as math" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="showcase/images/launcher-web.svg" alt="Web scope with browser history and search" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Calculator</b>: Math, units, chemical quantities, currency, date arithmetic, time zones, and number bases. Launcher detects the calculation type automatically and supports pinned types and replayable history</sub></td>
    <td align="center"><sub><b>Web</b>: Merged frecency-ranked bookmarks and history from connected Firefox and Chromium-based profiles, plus direct URL and web search</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="showcase/images/launcher-characters.svg" alt="Characters scope with emoji and Unicode symbols" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="showcase/images/launcher-actions.svg" alt="Result context actions menu" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Characters</b>: Multilingual emoji search in seven languages alongside Unicode symbols for math, arrows, currency, and typography, with emoji variants</sub></td>
    <td align="center"><sub><b>Context Actions</b>: Filterable action menus for opening, revealing, copying paths, running in a terminal, pinning, or trashing results</sub></td>
  </tr>
</table>

### Clipboard History

<p align="center">
  <img src="showcase/images/launcher-clipboard.svg" alt="Clipboard history with category filters and preview" width="100%">
</p>

- **Rich types and previews**: Captures and previews text, code, shell commands, images, links, file lists, and colors with category filters and pinned entries.
- **Privacy-aware storage**: Backed by local SQLite persistence, while items marked sensitive by password managers are held temporarily in memory only and never written to disk.

### Settings

<p align="center">
  <img src="showcase/images/settings-clipboard.svg" alt="Remy'a Launcher settings, Clipboard page" width="100%">
</p>

A dedicated settings window covers startup mode (on-demand or fast prewarmed startup), clipboard retention policy, application visibility, connected browser profiles, file search and preview preferences, emoji options, and the shared Material theme, with changes stored through Remya Core and applied immediately.

## ⚡ Performance

**v0.3.0**: Launcher opens in 106 ms with fast startup, which keeps 136 MiB resident at 0.1% of one CPU core while idle, or in 455 ms on demand (median of 10 opens with 3 displays, Intel Core Ultra 7 255H).

## ⌨️ Development

### Tech Stack & Architecture

- **Flutter**: FVM pins Flutter to `3.50.2`. Launcher uses Material Design 3 Expressive (`material_ui`), shared controls and typography from `remya_ui`, and file and folder icons from `remya_file_icons`.
- **Rust**: `2024` edition, managed as a Cargo workspace at the repository root using `rust-toolchain.toml`.
- **Sidecars & Services**: Native Rust binaries communicate with Flutter over local Unix sockets and structured stdio IPC; `remya-launcher-clipboard` and `remya-launcher-apps` run as resident systemd user services while `calculator`, `files`, and `web` launch on demand.
- **Wayland**: Native GTK runner dynamically linked against `gtk-layer-shell` for the floating overlay panel, IME handling, and the undecorated `--settings` window.
- **Core Integration**: Connects to `remya-core` over session D-Bus (`top.remya.Core1`) via the `remya_client` and `remya_ui` packages for shared themes, fonts, and atomic app-preference persistence.

```
┌────────────────────────────────────────────────────────┐
│                   Flutter UI Layer                     │
│  - MD3 Expressive launcher overlay & scope views       │
│  - Inline previews, action menus & --settings window   │
└───────────────────────────▲────────────────────────────┘
                            │ Unix sockets / stdio IPC
┌───────────────────────────▼────────────────────────────┐
│                    Rust Workspace                      │
│  - core: Shared search relevance ranking model         │
│  - apps & clipboard: Resident index & Wayland watcher  │
│  - files, web & calculator: On-demand sidecars         │
└───────────────────────────▲────────────────────────────┘
                            │ D-Bus (top.remya.Core1)
┌───────────────────────────▼────────────────────────────┐
│                   Remya Core (remyad)                  │
│  - Shared theme tokens, fonts & app preferences        │
└────────────────────────────────────────────────────────┘
```

- **Directory Structure**:
  - `lib/main.dart` and `lib/app.dart`: Application startup, CLI flag parsing, and root widget composition.
  - `lib/features/`: Feature-based Flutter UI, state, and controllers (`launcher`, `apps`, `windows`, `files`, `web`, `clipboard`, `calculator`, `emoji`, `preview`).
  - `lib/src/rust/`: Modular Rust crates (`core`, `apps`, `clipboard`, `calculator`, `files`, `web`).
  - `linux/`: Native GTK / `gtk-layer-shell` runner and desktop packaging metadata.
  - `packaging/aur/`: Arch Linux AUR packaging recipes.
  - `showcase/`: README adaptive SVG image generator; see [showcase/README.md](showcase/README.md).
  - `tool/install.py`: XDG installation and systemd user service helper script.

### Prerequisites & Setup

- FVM with the Flutter SDK pinned in [`.fvmrc`](.fvmrc)
- Rust toolchain (`2024` edition) managed via `rustup`
- A sibling `../remya-core` checkout during development to provide `packages/remya_client`, `packages/remya_ui` and `packages/remya_file_icons` (compiled release bundles do not require a sibling source checkout)
- **Remya Core** installed and enabled at runtime (providing `dbus-1/services/top.remya.Core1.service` and `top.remya.core.service`)
- Arch Linux runtime and native build dependencies:

| Dependency                                                                            | Purpose                                                             |
|:------------------------------------------------------------------------------------- |:------------------------------------------------------------------- |
| `gtk3`, `gtk-layer-shell`, `wayland`, `libxkbcommon`, `fontconfig`                    | Wayland layer-shell overlay, GTK runner, input, and font resolution |
| `ripgrep`                                                                             | File content search in the Files scope                              |
| `wl-clipboard`                                                                        | Wayland clipboard copy integration for file and text actions        |
| `clang`, `cmake`, `ninja`, `python`                                                   | Native Linux runner build and installation tooling                  |
| `inter-font`, `ttf-jetbrains-mono`, `noto-fonts-emoji`, `noto-fonts-cjk` *(optional)* | Default display, monospace, emoji, and CJK fonts                    |

```bash
fvm install
fvm flutter pub get --enforce-lockfile
```

### Validation & Local Installation

```bash
# Dart formatting, static analysis, and tests
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test
python -m unittest tool.test_install

# Rust formatting, lints, and tests
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked --workspace

# Linux debug build (keep debug and release builds sequential)
fvm flutter build linux --debug

# Release build and install to local XDG directories
fvm flutter build linux --release
python tool/install.py
```

## 📜 License

This project is released under the [PolyForm Noncommercial License 1.0.0](LICENSE). Third-party notices are included in `assets/licenses/`.
