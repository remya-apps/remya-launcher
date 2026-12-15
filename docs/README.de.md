<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Symbol von Remy'a Launcher">
</p>

<h1 align="center">Remy'a Launcher</h1>

<h3 align="center">Ein Launcher und Zwischenablage-Manager im Material Design 3 Expressive für Hyprland</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="License">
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

Ein tastaturorientierter Desktop-Launcher und Zwischenablage-Manager für **Linux Hyprland**, gebaut mit **Flutter** und **Material Design 3 Expressive** und getragen von modularen **Rust**-Diensten. Er vereint Anwendungs- und Fensterwechsel, lokale Dateisuche, Browserverlauf und Lesezeichen, Zwischenablageverlauf, Berechnungen sowie die Suche nach Emoji und Symbolen in einem schnellen Overlay.

<!-- Insert showcase hero video here (using GitHub assets, local video will not show in GitHub README). -->

> [!WARNING]
> Diese Software befindet sich derzeit in der **Beta** und kann Fehler oder Instabilität enthalten. Funktionen, Verhalten, CLI-Optionen und Konfigurationsschnittstellen werden noch verfeinert und können sich ändern.

## 🚀 Installation

### 1a. Arch Linux über das AUR

Das vorgefertigte Paket `remya-launcher-bin` mit dem bevorzugten AUR-Helfer installieren (oder mit `remya-launcher` aus dem Quelltext bauen). Dabei wird ein passendes Remya Core automatisch mitgezogen:

```bash
# paru
paru -S remya-launcher-bin

# oder yay
yay -S remya-launcher-bin
```

### 1b. NixOS x86_64 über ein Flake

Das Release-Flake zu den NixOS-Flake-Inputs hinzufügen.

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.3.0/remya-launcher-0.3.0-nix-x86_64.tar.gz";
```

`inputs.remya-launcher.nixosModules.default` zur `modules`-Liste des Systems hinzufügen und neu bauen. Das Modul installiert Launcher zusammen mit dem passenden Remya Core `0.5.0`.

### 1c. Manuelle Installation aus dem Release-Archiv (Arch Linux x86_64)

Zuerst [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) oder neuer und die unten aufgeführten Laufzeitabhängigkeiten installieren. Das Linux-x86_64-Release-Archiv und `SHA256SUMS` von [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.3.0) herunterladen. Das Archiv prüfen und das mitgelieferte `tool/install.py` ausführen.

```bash
# Laufzeitabhängigkeiten
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# Prüfsumme der Datei prüfen
sha256sum -c SHA256SUMS --ignore-missing

# Entpacken und installieren
tar --zstd -xf remya_launcher-0.3.0-linux-x86_64.tar.zst
cd remya_launcher-0.3.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland-Konfiguration

Die folgenden Tastenkürzel in die Hyprland-Lua-Konfiguration eintragen (zum Beispiel `~/.config/hypr/hyprland.lua`) und den Pfad der ausführbaren Datei an die Installation anpassen. Drücken und Loslassen der linken oder rechten Super-Taste schaltet Launcher um, und `Super+V` öffnet den Zwischenablageverlauf:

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

Im Rechner wählt `Ctrl+F` eine Rechenart oder kehrt zur automatischen Erkennung zurück.

## ✨ Funktionen

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Einheitliche Suche von Remy'a Launcher" width="100%">
</p>

- **Einheitliche Relevanzsuche**: Ordnet installierte Anwendungen, offene Hyprland-Fenster, lokale Dateien sowie Browserverlauf und Lesezeichen in einer Liste. Die Form der Glyphe kennzeichnet die Art jedes Treffers.
- **Apps und Fenster**: Startet Desktop-Anwendungen samt Desktop-Aktionen, wechselt zwischen offenen Hyprland-Fenstern, hält häufig genutzte Apps angeheftet und lernt aus Nutzungsgewohnheiten und Suchnähe.
- **Material Design 3 Expressive**: Formen, Typografie, Tastaturhinweise und helle/dunkle Farbschemata, die über Remya Core in der gesamten Remya-Suite geteilt werden.
- **Modulare Rust-Backends**: Dauerhafte Dienste halten die App-Indizierung und die Wayland-Zwischenablage sofort verfügbar, während die Sidecars für Dateien, Web und Rechner bei Bedarf starten.

### Suchbereiche und Aktionen

<table>
  <tr>
    <td colspan="2" align="center" valign="top">
      <img src="../showcase/images/launcher-files.svg" alt="Dateibereich mit eingebetteter Vorschau" width="100%">
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub><b>Dateien</b>: Suche nach Name, Pfad oder Inhalt mit parallelen Verzeichnisdurchläufen, Symbolen aus dem Material Icon Theme und eingebetteten Vorschauen von Dateien und Ordnern, einschließlich SVG- und Rasterbildern</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-calculator.svg" alt="Rechnerbereich, der eine Eingabe als Datum oder als Rechnung liest" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-web.svg" alt="Webbereich mit Browserverlauf und Suche" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Rechner</b>: Mathematik, Einheiten, chemische Größen, Währungen, Datumsrechnung, Zeitzonen und Zahlensysteme. Launcher erkennt die Rechenart automatisch und unterstützt festgelegte Arten sowie einen erneut abspielbaren Verlauf</sub></td>
    <td align="center"><sub><b>Web</b>: Zusammengeführte, nach Häufigkeit und Aktualität sortierte Lesezeichen und Verläufe verbundener Firefox- und Chromium-basierter Profile, plus direkte Adressen und Websuche</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-characters.svg" alt="Zeichenbereich mit Emoji und Unicode-Symbolen" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-actions.svg" alt="Kontextaktionsmenü eines Treffers" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Zeichen</b>: Mehrsprachige Emoji-Suche in sieben Sprachen neben Unicode-Symbolen für Mathematik, Pfeile, Währungen und Typografie, mit Emoji-Varianten</sub></td>
    <td align="center"><sub><b>Kontextaktionen</b>: Filterbare Aktionsmenüs zum Öffnen, Anzeigen, Kopieren von Pfaden, Ausführen im Terminal, Anheften oder in den Papierkorb Verschieben</sub></td>
  </tr>
</table>

### Zwischenablageverlauf

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="Zwischenablageverlauf mit Kategorienfiltern und Vorschau" width="100%">
</p>

- **Viele Typen und Vorschauen**: Erfasst und zeigt Text, Code, Shell-Befehle, Bilder, Links, Dateilisten und Farben, mit Kategorienfiltern und angehefteten Einträgen.
- **Speicherung mit Blick auf die Privatsphäre**: Lokale SQLite-Persistenz; Einträge, die Passwortmanager als sensibel markieren, bleiben nur vorübergehend im Arbeitsspeicher und werden nie auf die Platte geschrieben.

### Einstellungen

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Einstellungen von Remy'a Launcher, Seite Zwischenablage" width="100%">
</p>

Ein eigenes Einstellungsfenster umfasst den Startmodus (bei Bedarf oder schneller vorgewärmter Start), die Aufbewahrung der Zwischenablage, die Sichtbarkeit von Anwendungen, verbundene Browserprofile, Einstellungen für Dateisuche und Vorschau, Emoji-Optionen und das gemeinsame Material-Design. Änderungen werden über Remya Core gespeichert und sofort angewendet.

## ⚡ Leistung

**v0.3.0**: Mit schnellem Start öffnet sich Launcher in 106 ms und bleibt im Leerlauf mit 136 MiB bei 0.1% eines CPU-Kerns resident, oder in 455 ms auf Abruf (Median von 10 Öffnungen bei 3 Bildschirmen, Intel Core Ultra 7 255H).

## ⌨️ Entwicklung

### Technologiestapel und Architektur

- **Flutter**: FVM legt Flutter auf `3.50.2` fest. Launcher verwendet Material Design 3 Expressive (`material_ui`), gemeinsame Steuerelemente und Typografie aus `remya_ui` sowie Datei- und Ordnersymbole aus `remya_file_icons`.
- **Rust**: Edition `2024`, als Cargo-Workspace im Wurzelverzeichnis des Repositories verwaltet, mit `rust-toolchain.toml`.
- **Sidecars und Dienste**: Native Rust-Binärdateien sprechen mit Flutter über lokale Unix-Sockets und strukturiertes stdio-IPC; `remya-launcher-clipboard` und `remya-launcher-apps` laufen als dauerhafte systemd-Benutzerdienste, während `calculator`, `files` und `web` bei Bedarf starten.
- **Wayland**: Nativer GTK-Runner, dynamisch gegen `gtk-layer-shell` gelinkt, für das schwebende Overlay, die IME-Behandlung und das undekorierte Fenster `--settings`.
- **Core-Anbindung**: Verbindet sich über Sitzungs-D-Bus (`top.remya.Core1`) mit `remya-core`, über die Pakete `remya_client` und `remya_ui`, für gemeinsame Designs, Schriften und atomares Speichern der App-Einstellungen.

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

- **Verzeichnisstruktur**:
  - `lib/main.dart` und `lib/app.dart`: Start der Anwendung, Auswerten der CLI-Flags und Zusammensetzung des Wurzel-Widgets.
  - `lib/features/`: Nach Funktionen gegliederte Flutter-Oberfläche, Zustand und Controller (`launcher`, `apps`, `windows`, `files`, `web`, `clipboard`, `calculator`, `emoji`, `preview`).
  - `lib/src/rust/`: Modulare Rust-Crates (`core`, `apps`, `clipboard`, `calculator`, `files`, `web`).
  - `linux/`: Nativer GTK- / `gtk-layer-shell`-Runner und Metadaten für die Desktop-Paketierung.
  - `packaging/aur/`: AUR-Paketrezepte für Arch Linux.
  - `showcase/`: Generator für die adaptiven SVG-Bilder der README; siehe [showcase/README.md](../showcase/README.md).
  - `tool/install.py`: Hilfsskript für die XDG-Installation und den systemd-Benutzerdienst.

### Voraussetzungen und Einrichtung

- FVM mit dem in [`.fvmrc`](../.fvmrc) festgelegten Flutter-SDK
- Rust-Werkzeugkette (Edition `2024`), verwaltet über `rustup`
- Während der Entwicklung ein benachbarter Checkout `../remya-core`, der `packages/remya_client`, `packages/remya_ui` und `packages/remya_file_icons` bereitstellt (kompilierte Release-Pakete brauchen keinen benachbarten Quelltext-Checkout)
- **Remya Core** zur Laufzeit installiert und aktiviert (stellt `dbus-1/services/top.remya.Core1.service` und `top.remya.core.service` bereit)
- Laufzeit- und native Bauabhängigkeiten unter Arch Linux:

| Abhängigkeit                                                                          | Zweck                                                                    |
|:------------------------------------------------------------------------------------- |:------------------------------------------------------------------------ |
| `gtk3`, `gtk-layer-shell`, `wayland`, `libxkbcommon`, `fontconfig`                    | Wayland-Layer-Shell-Overlay, GTK-Runner, Eingabe und Schriftauflösung    |
| `ripgrep`                                                                             | Inhaltssuche im Dateibereich                                             |
| `wl-clipboard`                                                                        | Kopieren in die Wayland-Zwischenablage für Datei- und Textaktionen       |
| `clang`, `cmake`, `ninja`, `python`                                                   | Bau des nativen Linux-Runners und Installationswerkzeuge                 |
| `inter-font`, `ttf-jetbrains-mono`, `noto-fonts-emoji`, `noto-fonts-cjk` *(optional)* | Standardschriften für Oberfläche, Monospace, Emoji und CJK               |

```bash
fvm install
fvm flutter pub get --enforce-lockfile
```

### Prüfung und lokale Installation

```bash
# Dart-Formatierung, statische Analyse und Tests
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test
python -m unittest tool.test_install

# Rust-Formatierung, Lints und Tests
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked --workspace

# Linux-Debug-Build (Debug- und Release-Builds nacheinander ausführen)
fvm flutter build linux --debug

# Release-Build und Installation in die lokalen XDG-Verzeichnisse
fvm flutter build linux --release
python tool/install.py
```

## 📜 Lizenz

Dieses Projekt steht unter der [PolyForm Noncommercial License 1.0.0](../LICENSE). Hinweise zu Drittanbietern liegen in `assets/licenses/`.
