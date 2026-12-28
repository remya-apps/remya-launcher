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
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.4.0/remya-launcher-0.4.0-nix-x86_64.tar.gz";
```

`inputs.remya-launcher.nixosModules.default` zur `modules`-Liste des Systems hinzufügen und neu bauen. Das Modul installiert Launcher zusammen mit dem passenden Remya Core `0.6.0`.

### 1c. Manuelle Installation aus dem Release-Archiv (Arch Linux x86_64)

Zuerst [Remya Core 0.6.0](https://github.com/remya-apps/remya-core/releases/tag/v0.6.0) oder neuer und die unten aufgeführten Laufzeitabhängigkeiten installieren. Das Linux-x86_64-Release-Archiv und `SHA256SUMS` von [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.4.0) herunterladen. Das Archiv prüfen und das mitgelieferte `tool/install.py` ausführen.

```bash
# Laufzeitabhängigkeiten
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# Prüfsumme der Datei prüfen
sha256sum -c SHA256SUMS --ignore-missing

# Entpacken und installieren
tar --zstd -xf remya_launcher-0.4.0-linux-x86_64.tar.zst
cd remya_launcher-0.4.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland-Konfiguration

Auf Builds mit der Einstellungsseite **Tastenkürzel** diese mit `remya_launcher --settings shortcuts` öffnen, um globale Tasten für Launcher, Zwischenablage und Zeichen zuzuweisen.

Für die manuelle Konfiguration diese Bindungen in die Hyprland-Lua-Konfiguration eintragen (zum Beispiel `~/.config/hypr/hyprland.lua`) und den Pfad der ausführbaren Datei an die Installation anpassen. Das Loslassen einer der Super-Tasten schaltet Launcher um, und `Super+V` öffnet den Zwischenablageverlauf.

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

Standardmäßig wechseln `Ctrl+F` und `Ctrl+Shift+F` vorwärts und rückwärts durch die Rechner-Modi, einschließlich automatischer Erkennung.

## ✨ Funktionen

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Einheitliche Suche von Remy'a Launcher" width="840">
</p>

- **Einheitliche Relevanzsuche**: Ordnet installierte Anwendungen, offene Hyprland-Fenster, lokale Dateien sowie Browserverlauf und Lesezeichen in einer Liste. Die Form der Glyphe kennzeichnet die Art jedes Treffers.
- **Apps und Fenster**: Startet Desktop-Anwendungen samt Desktop-Aktionen, wechselt zwischen offenen Hyprland-Fenstern, hält häufig genutzte Apps angeheftet und lernt aus Nutzungsgewohnheiten und Suchnähe.
- **Material Design 3 Expressive**: Formen, Typografie, Tastaturhinweise und helle/dunkle Farbschemata, die über Remya Core in der gesamten Remya-Suite geteilt werden. Die Oberfläche folgt der Spracheinstellung von Remya und unterstützt 20 Gebietsschemata.
- **Modulare Rust-Backends**: Dauerhafte Dienste halten die App-Indizierung und die Wayland-Zwischenablage sofort verfügbar, während die Sidecars für Dateien, Web und Rechner bei Bedarf starten.

### Suchbereiche und Aktionen

<p align="center">
  <img src="../showcase/images/launcher-files.svg" alt="Dateibereich mit eingebetteter Vorschau" width="930">
</p>

**Dateien**: Suche nach Name, Pfad oder Inhalt mit parallelen Verzeichnisdurchläufen, Symbolen aus dem Material Icon Theme und eingebetteten Vorschauen von Dateien und Ordnern, einschließlich SVG- und Rasterbildern.

<p align="center">
  <img src="../showcase/images/launcher-calculator.svg" alt="Rechnerbereich, der eine Eingabe als Datum oder als Rechnung liest" width="840">
</p>

**Rechner**: Mathematik, Einheiten, chemische Größen, Währungen, Datumsrechnung, Zeitzonen und Zahlensysteme. Launcher erkennt die Rechenart automatisch und unterstützt festgelegte Arten sowie einen erneut abspielbaren Verlauf.

<p align="center">
  <img src="../showcase/images/launcher-web.svg" alt="Webbereich mit Browserverlauf und Suche" width="840">
</p>

**Web**: Zusammengeführte, nach Häufigkeit und Aktualität sortierte Lesezeichen und Verläufe verbundener Firefox- und Chromium-basierter Profile, plus direkte Adressen und Websuche.

<p align="center">
  <img src="../showcase/images/launcher-characters.svg" alt="Zeichenbereich mit Emoji und Unicode-Symbolen" width="840">
</p>

**Zeichen**: Mehrsprachige Emoji-Suche in sieben Sprachen neben Unicode-Symbolen für Mathematik, Pfeile, Währungen und Typografie, mit Emoji-Varianten.

<p align="center">
  <img src="../showcase/images/launcher-actions.svg" alt="Kontextaktionsmenü eines Treffers" width="930">
</p>

**Kontextaktionen**: Filterbare Aktionsmenüs zum Öffnen, Anzeigen, Kopieren von Pfaden, Ausführen im Terminal, Anheften oder in den Papierkorb Verschieben.

### Zwischenablageverlauf

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="Zwischenablageverlauf mit Kategorienfiltern und Vorschau" width="1010">
</p>

- **Viele Typen und Vorschauen**: Erfasst und zeigt Text, Code, Shell-Befehle, Bilder, Links, Dateilisten und Farben, mit Kategorienfiltern und angehefteten Einträgen.
- **Speicherung mit Blick auf die Privatsphäre**: Lokale SQLite-Persistenz; Einträge, die Passwortmanager als sensibel markieren, bleiben nur vorübergehend im Arbeitsspeicher und werden nie auf die Platte geschrieben.

### Einstellungen

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Einstellungen von Remy'a Launcher, Seite Zwischenablage" width="792">
</p>

Die Launcher-Einstellungen umfassen die Aufbewahrung der Zwischenablage, den Startmodus, die Sichtbarkeit von Anwendungen, Browserprofile, Dateisuche und Vorschau, Emoji-Optionen und das gemeinsame Material-Design. Remya Core speichert diese Einstellungen, und Änderungen greifen sofort.

### Tastenkürzel

<p align="center">
  <img src="../showcase/images/settings-shortcuts.svg" alt="Launcher-Einstellungen mit globalen Hyprland-Bindungen und durchsuchbaren Tastenkürzeln in der App" width="792">
</p>

- **Globale Tastenkürzel** können Launcher umschalten oder Zwischenablage bzw. Zeichen direkt öffnen. Die Aufnahme warnt, wenn eine andere Hyprland-Aktion dieselben Tasten bereits verwendet.
- **Tastenkürzel in der App** lassen sich nach Aktion oder Tastenkombination durchsuchen. Bindungen können sich je Suchbereich unterscheiden, und Standardwerte lassen sich einzeln oder auf einmal wiederherstellen.

## ⚡ Leistung

**v0.4.0**: Mit schnellem Start öffnet sich Launcher in 182 ms und bleibt im Leerlauf mit 144 MiB bei 0.1% eines CPU-Kerns resident, oder in 527 ms auf Abruf (Median von 10 Öffnungen bei 3 Bildschirmen, Intel Core Ultra 7 255H).

## ⌨️ Entwicklung

Stack, Einrichtung und Prüfungen stehen in der Dokumentation:

- [Entwicklung](https://apps.remya.top/de/docs/launcher/development): Stack, Repository und Prüfungen
- [Konfiguration und Interna](https://apps.remya.top/de/docs/launcher/internals): Dienste, Rangfolge und Abhängigkeiten
- [Befehlszeile](https://apps.remya.top/de/docs/launcher/cli): Flags und Einstiege
- [Benchmark](https://apps.remya.top/de/docs/launcher/benchmark): Start, Speicher und CPU

## 📜 Lizenz

Dieses Projekt steht unter der [PolyForm Noncommercial License 1.0.0](../LICENSE). Hinweise zu Drittanbietern liegen in `assets/licenses/`.
