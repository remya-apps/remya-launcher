<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remya Launcher">
</p>

<h1 align="center">Remya Launcher</h1>

<h3 align="center">Ein Launcher und Zwischenablage-Manager im Material Design 3 Expressive für Hyprland</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.0-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter 3.50.0">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?style=flat-square&logo=rust&logoColor=white" alt="Rust 2024">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial%201.0.0-4C1?style=flat-square" alt="License: PolyForm Noncommercial 1.0.0">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ru.md">Русский</a> ·
  <strong>Deutsch</strong> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

> [!NOTE]
> **0.1.0 Beta** für Hyprland unter Linux.

Remy'a Launcher vereint das Starten von Apps, den Fensterwechsel, die lokale Suche, den Zwischenablageverlauf und Berechnungen in einem tastaturorientierten Panel mit Material Design 3 Expressive.

<p align="center">
  <img src="../showcase/search.png" width="820" alt="App-, Datei- und Browserverlaufstreffer für dieselbe Suche">
</p>

## ✨ Funktionen

- **Apps und Fenster** — Installierte Apps starten, zwischen geöffneten Hyprland-Fenstern wechseln, häufig genutzte Apps anheften und Desktop-Aktionen aus den Treffern aufrufen.
- **Dateien** — Dateien nach Name, Pfad oder Inhalt suchen, direkt im Panel ansehen und öffnen, kopieren oder anheften.
- **Web** — Lesezeichen und Verlauf der ausgewählten Firefox- und Chromium-basierten Profile durchsuchen. Auch Webadressen und direkte Websuchen sind möglich.
- **Zwischenablageverlauf** — Kürzlich kopierte Texte, Bilder, Links, Dateien und Farben wiederverwenden und nützliche Einträge anheften. Als sensibel markierte Einträge bleiben vorübergehend im Arbeitsspeicher.
- **Rechner** — Ausdrücke lokal auswerten und Einheiten, Zahlensysteme, Zeitzonen und chemische Größen umrechnen. Ergebnisse lassen sich kopieren und frühere Berechnungen erneut aufrufen.
- **Zeichen** — Emojis in sieben Sprachen und mathematische, typografische und Währungssymbole suchen. Emoji-Varianten auswählen und Zeichen kopieren.

<p align="center">
  <img src="../showcase/files.png" width="820" alt="Dateiergebnisse mit einer Vorschau des ausgewählten Ordners">
</p>

Die Beispiele sind mit den Flutter-Vorschauen von Launcher gerendert. [Vorschaubilder neu erzeugen](../showcase/README.md).

## 🚀 Installation

### Arch Linux (AUR)

Das vorkompilierte Paket installiert automatisch eine kompatible Version von Remya Core. Das Quellpaket heißt `remya-launcher`.

```bash
paru -S remya-launcher-bin
```

### NixOS

Launcher als Flake-Eingabe hinzufügen, `inputs.remya-launcher.nixosModules.default` in die Modulliste des Hosts aufnehmen und die Konfiguration neu bauen. Das Modul installiert Launcher und die passende Version von Remya Core `0.3.0`.

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remyhuang03/remya-launcher/releases/download/v0.1.0/remya-launcher-0.1.0-nix-x86_64.tar.gz";
```

### Manuelle Archivinstallation (Arch Linux x86_64)

Zuerst [Remya Core 0.3.0](https://github.com/remyhuang03/remya-core/releases/tag/v0.3.0) und die Laufzeitpakete installieren. Das Launcher-Archiv und `SHA256SUMS` aus dem [Release 0.1.0](https://github.com/remyhuang03/remya-launcher/releases/tag/v0.1.0) herunterladen und im Download-Verzeichnis die folgenden Befehle ausführen.

```bash
sudo pacman -S --needed gtk3 gtk-layer-shell inter-font fontconfig ripgrep wl-clipboard
sha256sum -c SHA256SUMS
tar --zstd -xf remya_launcher-0.1.0-linux-x86_64.tar.zst
cd remya_launcher-0.1.0-linux-x86_64
python tool/install.py
```

## ⌨️ Entwicklung

### Tech-Stack & Architektur

- **Frontend**: Flutter & Dart (über `.fvmrc` auf `3.50.0` fixiert) mit `material_ui` (Material Design 3 Expressive) und `flutter_svg`.
  - `lib/app.dart` & `lib/main.dart`: Anwendungsaufbau, CLI-Flag-Verarbeitung (`--clipboard`, `--settings`, `--preview=...`) und Lizenzregistrierung.
  - `lib/features/launcher/`: Launcher-Panel, Suchfeld, Bereichs-Chips, Ergebnis-/Pin-Zeilen, Tastenhinweise, Rechnerkarte, Dateivorschau und Aktionsmenü.
  - `lib/features/clipboard/`: Live-Zwischenablage-Seite, Unix-Socket-Client, Typvorschauen und Zwischenablage-Aktionen.
  - `lib/features/files/`: Dateinamen-, Pfad- und Inhaltssuche, Dateiaktionen, Vorschauen und Einstellungen.
  - `lib/features/web/`: Web-Ergebnisse, Tastaturaktionen, Profileinstellungen und der Web-Sidecar-Client.
  - `lib/features/preview/`: Interaktive Design-Beispiele aus wiederverwendbaren Steuerelementen.
- **Backend**: Rust-Workspace (`edition = "2024"`, `resolver = "3"`) im Repository-Stammverzeichnis:
  - `lib/src/rust/clipboard/`: Wayland-Zwischenablage-Daemon (`remya-launcher-clipboard`), SQLite-Persistenz und IPC-Server.
  - `lib/src/rust/apps/`: Residenter Anwendungsindex, Paketabfragen und Hyprland-Fensteraktionen.
  - `lib/src/rust/calculator/`: Lokale Auswertung, Vervollständigungen und Rechnerverlauf.
  - `lib/src/rust/files/`: On-Demand-Files-Sidecar für Suche, Vorschauen, Aktionen und optionalen Verlauf.
  - `lib/src/rust/web/`: On-Demand-Web-Sidecar mit Browser-Readern, privatem SQLite-Index und Browser-Dispatch.
  - `lib/src/rust/core/`: Kern-Rust-Crate (reserviert für gemeinsame Launcher-Backend-Logik).

### Voraussetzungen & Einrichtung

Platzieren Sie den Remya-Core-Checkout neben diesem Repository als `../remya-core`, damit Flutter `remya_client` und `remya_ui` auflösen kann. Installieren Sie GTK 3, `gtk-layer-shell`, CMake, Ninja, Clang, Python 3, `inter-font`, FVM und die in `rust-toolchain.toml` definierte Rust-Toolchain. Die Inhaltssuche in Files nutzt `ripgrep`, und „Datei kopieren“ verwendet unter Wayland `wl-copy` aus `wl-clipboard`.

```bash
fvm install
fvm flutter pub get --enforce-lockfile
fvm flutter run -d linux
```

Um eine Design-Vorschau aus einem Debug-Build zu prüfen:

```bash
build/linux/x64/debug/bundle/remya_launcher --preview=files
```

### Validierung & lokale Installation

Formatierung, statische Analyse, Tests sowie sequenzielle Debug- und Release-Builds ausführen:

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

Installieren Sie das Release-Bundle, den Desktop-Eintrag sowie die systemd-Benutzereinheiten `top.remya.launcher.clipboard.service` und `top.remya.launcher.apps.service` unter `$XDG_DATA_HOME`. Rechner, Files und Web laufen bei Bedarf (On-Demand).

```bash
python tool/install.py
~/.local/bin/remya_launcher --clipboard
```

Siehe [Tastenkürzel für Hyprland](../README.md#hyprland-shortcuts).

## 📜 Lizenz

Remya Launcher steht unter der [PolyForm Noncommercial License 1.0.0](../LICENSE). Material Symbols und Hinweise zu Drittanbietern befinden sich in `assets/licenses/`.
