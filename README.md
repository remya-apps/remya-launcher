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
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.4.0/remya-launcher-0.4.0-nix-x86_64.tar.gz";
```

Add `inputs.remya-launcher.nixosModules.default` to your system's `modules` list and rebuild. The module installs Launcher together with its matching Remya Core `0.6.0`.

### 1c. Manual Arch Linux installation from the release archive (x86_64)

First install [Remya Core 0.6.0](https://github.com/remya-apps/remya-core/releases/tag/v0.6.0) or later and the runtime dependencies listed below. Download the Linux x86_64 release archive and `SHA256SUMS` from [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.4.0). Verify the archive and run the bundled `tool/install.py`.

```bash
# Runtime dependencies
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# Verify file checksum
sha256sum -c SHA256SUMS --ignore-missing

# Extract and install
tar --zstd -xf remya_launcher-0.4.0-linux-x86_64.tar.zst
cd remya_launcher-0.4.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland Configuration

On builds with the **Shortcuts** settings page, open it with `remya_launcher --settings shortcuts` to assign global keys for Launcher, Clipboard, and Characters.

For manual configuration, add these bindings to your Hyprland Lua configuration (e.g., `~/.config/hypr/hyprland.lua`) and adjust the executable path for your installation. Releasing either Super key toggles Launcher, and `Super+V` opens clipboard history.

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

By default, `Ctrl+F` and `Ctrl+Shift+F` cycle forward and backward through Calculator’s modes, including automatic detection.

## ✨ Features

<p align="center">
  <img src="showcase/images/launcher-all.svg" alt="Remy'a Launcher unified search" width="840">
</p>

- **Unified relevance search**: Ranks installed applications, open Hyprland windows, local files, and browser history and bookmarks together in one list, with shape-coded glyphs distinguishing each result kind.
- **Apps and windows**: Launches desktop applications with desktop actions, switches between open Hyprland windows, keeps frequent apps pinned, and learns from usage habits and query affinity.
- **Material Design 3 Expressive**: Shapes, typography, keyboard hints, and light/dark color schemes shared across the Remya suite through Remya Core. The interface follows Remya's language setting and supports 20 locales.
- **Modular Rust backends**: Resident services keep app indexing and Wayland clipboard capture instant, while files, web, and calculator sidecars run on demand.

### Search Scopes &amp; Actions

<p align="center">
  <img src="showcase/images/launcher-files.svg" alt="Files scope with inline preview" width="930">
</p>

**Files**: Search by name, path, or contents with parallel directory walks, Material Icon Theme icons, and inline file and folder previews, including SVG and raster images.

<p align="center">
  <img src="showcase/images/launcher-calculator.svg" alt="Calculator scope reading one input as a date or as math" width="840">
</p>

**Calculator**: Math, units, chemical quantities, currency, date arithmetic, time zones, and number bases. Launcher detects the calculation type automatically and supports pinned types and replayable history.

<p align="center">
  <img src="showcase/images/launcher-web.svg" alt="Web scope with browser history and search" width="840">
</p>

**Web**: Merged frecency-ranked bookmarks and history from connected Firefox and Chromium-based profiles, plus direct URL and web search.

<p align="center">
  <img src="showcase/images/launcher-characters.svg" alt="Characters scope with emoji and Unicode symbols" width="840">
</p>

**Characters**: Multilingual emoji search in seven languages alongside Unicode symbols for math, arrows, currency, and typography, with emoji variants.

<p align="center">
  <img src="showcase/images/launcher-actions.svg" alt="Result context actions menu" width="930">
</p>

**Context Actions**: Filterable action menus for opening, revealing, copying paths, running in a terminal, pinning, or trashing results.

### Clipboard History

<p align="center">
  <img src="showcase/images/launcher-clipboard.svg" alt="Clipboard history with category filters and preview" width="1010">
</p>

- **Rich types and previews**: Captures and previews text, code, shell commands, images, links, file lists, and colors with category filters and pinned entries.
- **Privacy-aware storage**: Backed by local SQLite persistence, while items marked sensitive by password managers are held temporarily in memory only and never written to disk.

### Settings

<p align="center">
  <img src="showcase/images/settings-clipboard.svg" alt="Remy'a Launcher settings, Clipboard page" width="792">
</p>

Launcher settings cover clipboard retention, startup mode, application visibility, browser profiles, file search and previews, emoji options, and the shared Material theme. Remya Core stores these preferences and changes take effect immediately.

### Keyboard Shortcuts

<p align="center">
  <img src="showcase/images/settings-shortcuts.svg" alt="Launcher settings with global Hyprland bindings and searchable in-app shortcuts" width="792">
</p>

- **Global shortcuts** can toggle Launcher or open Clipboard or Characters directly. The recorder warns when another Hyprland action already uses the same keys.
- **In-app shortcuts** are searchable by action or key combination. Bindings can differ between search scopes, and defaults can be restored individually or all at once.

## ⚡ Performance

**v0.4.0**: Launcher opens in 182 ms with fast startup, which keeps 144 MiB resident at 0.1% of one CPU core while idle, or in 527 ms on demand (median of 10 opens with 3 displays, Intel Core Ultra 7 255H).

## ⌨️ Development

Stack, setup and checks are in the documentation:

- [Development](https://apps.remya.top/docs/launcher/development): stack, repository layout and checks
- [Configuration and internals](https://apps.remya.top/docs/launcher/internals): services, ranking and dependencies
- [Command line](https://apps.remya.top/docs/launcher/cli): flags and entry points
- [Benchmark](https://apps.remya.top/docs/launcher/benchmark): startup, memory and CPU

## 📜 License

This project is released under the [PolyForm Noncommercial License 1.0.0](LICENSE). Third-party notices are included in `assets/licenses/`.
