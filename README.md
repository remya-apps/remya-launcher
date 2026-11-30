<p align="center">
  <img src="assets/icons/app_icon-full.svg" width="128" alt="Remya Launcher">
</p>

<h1 align="center">Remy'a Launcher</h1>

<h3 align="center">A Material Design 3 Expressive launcher and clipboard manager for Hyprland</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.0-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter 3.50.0">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?style=flat-square&logo=rust&logoColor=white" alt="Rust 2024">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial%201.0.0-4C1?style=flat-square" alt="License: PolyForm Noncommercial 1.0.0">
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

> [!WARNING]
> This software is currently in **Beta** and may contain bugs or instability. Features and behavior are still being refined, and performance optimization is ongoing.

Remy'a Launcher brings application and window switching, local search, clipboard history, and calculation into a single keyboard-first panel built with Material Design 3 Expressive.

<p align="center">
  <img src="showcase/search.png" width="820" alt="Launcher showing application, file, and browser-history results for one search">
</p>

## ✨ Features

- **Apps and windows** — Launch installed apps and switch between open Hyprland windows. Keep frequently used apps pinned and access desktop actions from results.
- **Files** — Find files by name, path, or contents. Preview files in the panel and access actions such as opening, copying, and pinning.
- **Web** — Search bookmarks and history from Firefox and Chromium-based profiles you choose to connect. Open a typed address or search the web directly.
- **Clipboard history** — Find and reuse recent text, images, links, files, and colors. Keep useful entries pinned. Clipboard items marked sensitive are held temporarily in memory.
- **Calculator** — Evaluate expressions locally and convert units, number bases, time zones, and chemical quantities. Copy results and revisit previous calculations.
- **Characters** — Search emoji in seven languages and find symbols for math, currency, and typography. Choose emoji variants and copy characters from the picker.

<p align="center">
  <img src="showcase/files.png" width="820" alt="Launcher file results with a preview of the selected folder">
</p>

The examples are rendered from Launcher's Flutter previews. [Regenerate the showcase images](showcase/README.md).

## 🚀 Installation

### Arch Linux (AUR)

Install the prebuilt package. It pulls in a compatible Remya Core automatically. The source package is available as `remya-launcher`.

```bash
paru -S remya-launcher-bin
```

### NixOS

Add Launcher as a flake input, then add `inputs.remya-launcher.nixosModules.default` to the host's modules list and rebuild. The module installs Launcher and its matching Remya Core `0.3.0`.

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remyhuang03/remya-launcher/releases/download/v0.1.0/remya-launcher-0.1.0-nix-x86_64.tar.gz";
```

### Manual archive (Arch Linux x86_64)

Install [Remya Core 0.3.0](https://github.com/remyhuang03/remya-core/releases/tag/v0.3.0) and the runtime packages first. Download the Launcher archive and `SHA256SUMS` from the [0.1.0 release](https://github.com/remyhuang03/remya-launcher/releases/tag/v0.1.0) and run these commands in the download directory.

```bash
sudo pacman -S --needed gtk3 gtk-layer-shell inter-font fontconfig ripgrep wl-clipboard
sha256sum -c SHA256SUMS
tar --zstd -xf remya_launcher-0.1.0-linux-x86_64.tar.zst
cd remya_launcher-0.1.0-linux-x86_64
python tool/install.py
```

## ⌨️ Development

### Tech Stack & Architecture

- **Frontend**: Flutter & Dart (pinned via `.fvmrc` to `3.50.0`) with `material_ui` (Material Design 3 Expressive) and `flutter_svg`.
  - `lib/app.dart` & `lib/main.dart`: Application composition, CLI flag handling (`--clipboard`, `--characters`, `--settings`, `--preview=...`), and license registration.
  - `lib/features/launcher/`: Launcher panel, search field, scope chips, result/pinned rows, keycap hints, calculator card, file preview, and action menu.
  - `lib/features/clipboard/`: Live clipboard page, Unix socket client, type previews, and clipboard actions.
  - `lib/features/files/`: Filename, path, and content search, file actions, previews, and settings.
  - `lib/features/web/`: Web results, keyboard actions, profile settings, and the Web sidecar client.
  - `lib/features/preview/`: Interactive design examples assembled from reusable controls.
- **Backend**: Rust (`edition = "2024"`, `resolver = "3"`) workspace at the repository root:
  - `lib/src/rust/clipboard/`: Wayland clipboard watcher daemon (`remya-launcher-clipboard`), SQLite persistence, and IPC server.
  - `lib/src/rust/apps/`: Resident application index, package lookups, and Hyprland window actions.
  - `lib/src/rust/calculator/`: Local evaluation, completions, and calculator history.
  - `lib/src/rust/files/`: On-demand Files sidecar for search, previews, actions, and opted-in history.
  - `lib/src/rust/web/`: On-demand Web sidecar with browser readers, a private SQLite index, and browser dispatch.
  - `lib/src/rust/core/`: Core Rust crate (reserved for shared launcher backend logic).

### Prerequisites & Setup

Place the Remya Core checkout alongside this repository as `../remya-core` so Flutter can resolve `remya_client` and `remya_ui`. Install GTK 3, `gtk-layer-shell`, CMake, Ninja, Clang, Python 3, `inter-font`, FVM, and the Rust toolchain in `rust-toolchain.toml`. Files content search uses `ripgrep`, and Copy file uses `wl-copy` from `wl-clipboard` on Wayland.

```bash
fvm install
fvm flutter pub get --enforce-lockfile
fvm flutter run -d linux
```

To inspect a design preview from a debug build:

```bash
build/linux/x64/debug/bundle/remya_launcher --preview=files
```

### NixOS development

Use sibling Launcher and Core checkouts. Follow `../remya-core/docs/nixos-debug.md`
for the guest Hyprland session and isolated XDG roots. With those roots set,
copy the Launcher registration before starting Core.

```sh
install -Dm644 linux/packaging/remya-launcher.json "$XDG_DATA_HOME/remya/apps/remya-launcher.json"
```

From the Launcher checkout in that session, enter the shell and build the
debug bundle.

```sh
nix-shell -I nixpkgs=channel:nixos-unstable
fvm install --no-setup --skip-pub-get
fvm flutter precache --linux
fvm flutter pub get --enforce-lockfile
fvm flutter build linux --debug
GDK_BACKEND=wayland build/linux/x64/debug/bundle/remya_launcher --characters
```

Check that the Characters panel accepts keyboard input and closes with Escape.
Run the bundle inside the Nix shell throughout the session. Use desktop-entry
search to test launching apps. Arch package search and installation rely on
pacman.

### Validation & Local Installation

Run formatting, static analysis, tests, and sequential debug/release builds:

```bash
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test
python -m unittest tool.test_install
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked --workspace
fvm flutter build linux --debug
fvm flutter build linux --release
```

Install the release bundle, desktop entry, and the `top.remya.launcher.clipboard.service` and `top.remya.launcher.apps.service` systemd user units under `$XDG_DATA_HOME`. Calculator, Files, and Web run on demand.

```bash
python tool/install.py
~/.local/bin/remya_launcher --clipboard
```

### Hyprland Shortcuts

Use this Hyprland Lua snippet to replace existing Launcher bindings. Press and release either Super key on its own to toggle Launcher. Super+V opens clipboard history. Adjust the executable path for your installation.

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

## 📜 License

Remya Launcher is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE). Material Symbols and third-party notices are included in `assets/licenses/`.
