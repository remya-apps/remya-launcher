<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Icono de Remy'a Launcher">
</p>

<h1 align="center">Remy'a Launcher</h1>

<h3 align="center">Un lanzador y gestor de portapapeles con Material Design 3 Expressive para Hyprland</h3>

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
  <a href="README.de.md">Deutsch</a> ·
  <strong>Español</strong> ·
  <a href="README.ja.md">日本語</a>
</p>

Un lanzador de escritorio y gestor de portapapeles pensado para el teclado, para **Linux Hyprland**, creado con **Flutter** y **Material Design 3 Expressive**, y respaldado por servicios modulares en **Rust**. Reúne el cambio de aplicaciones y ventanas, la búsqueda local de archivos, el historial y los marcadores del navegador, el historial del portapapeles, el cálculo y la búsqueda de emoji y símbolos en un único panel flotante y rápido.

<!-- Insert showcase hero video here (using GitHub assets, local video will not show in GitHub README). -->

> [!WARNING]
> Este software está actualmente en **Beta** y puede contener fallos o inestabilidad. Las funciones, el comportamiento, las opciones de la CLI y las interfaces de configuración siguen afinándose y pueden cambiar.

## 🚀 Instalación

### 1a. Arch Linux mediante AUR

Instala el paquete precompilado `remya-launcher-bin` (o compílalo desde el código con `remya-launcher`) con el asistente de AUR que prefieras. Incorpora automáticamente un Remya Core compatible:

```bash
# paru
paru -S remya-launcher-bin

# o yay
yay -S remya-launcher-bin
```

### 1b. NixOS x86_64 mediante flake

Añade el flake de la versión publicada a las entradas del flake de NixOS.

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.3.0/remya-launcher-0.3.0-nix-x86_64.tar.gz";
```

Añade `inputs.remya-launcher.nixosModules.default` a la lista `modules` del sistema y reconstruye. El módulo instala Launcher junto con su Remya Core correspondiente `0.3.0`.

### 1c. Instalación manual desde el archivo de la versión (Arch Linux x86_64)

Instala primero [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) o posterior y las dependencias de ejecución indicadas más abajo. Descarga el archivo de la versión para Linux x86_64 y `SHA256SUMS` desde [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.3.0). Verifica el archivo y ejecuta el `tool/install.py` incluido.

```bash
# Dependencias de ejecución
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# Verificar la suma de comprobación
sha256sum -c SHA256SUMS --ignore-missing

# Extraer e instalar
tar --zstd -xf remya_launcher-0.3.0-linux-x86_64.tar.zst
cd remya_launcher-0.3.0-linux-x86_64
python tool/install.py
```

### 2. Configuración de Hyprland

Añade los siguientes atajos a la configuración Lua de Hyprland (por ejemplo, `~/.config/hypr/hyprland.lua`) y ajusta la ruta del ejecutable según tu instalación. Pulsar y soltar la tecla Super izquierda o derecha alterna Launcher, y `Super+V` abre el historial del portapapeles:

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

En la calculadora, pulsa `Ctrl+F` para elegir un tipo de cálculo o volver a la detección automática.

## ✨ Características

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Búsqueda unificada de Remy'a Launcher" width="100%">
</p>

- **Búsqueda unificada por relevancia**: Ordena en una sola lista las aplicaciones instaladas, las ventanas abiertas de Hyprland, los archivos locales y el historial y los marcadores del navegador, con glifos de forma distinta para cada tipo de resultado.
- **Aplicaciones y ventanas**: Lanza aplicaciones de escritorio con sus acciones, cambia entre ventanas abiertas de Hyprland, mantiene fijas las aplicaciones frecuentes y aprende de los hábitos de uso y de la afinidad con la consulta.
- **Material Design 3 Expressive**: Formas, tipografía, indicaciones de teclado y esquemas de color claro/oscuro compartidos en toda la suite Remya a través de Remya Core.
- **Backends modulares en Rust**: Los servicios residentes hacen inmediatas la indexación de aplicaciones y la captura del portapapeles de Wayland, mientras que los procesos auxiliares de archivos, web y calculadora arrancan bajo demanda.

### Ámbitos de búsqueda y acciones

<table>
  <tr>
    <td colspan="2" align="center" valign="top">
      <img src="../showcase/images/launcher-files.svg" alt="Ámbito de archivos con vista previa en línea" width="100%">
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub><b>Archivos</b>: Búsqueda por nombre, ruta o contenido con recorridos de directorios en paralelo, iconos de Material Icon Theme y vistas previas en línea de archivos y carpetas, incluidas imágenes SVG y de mapa de bits</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-calculator.svg" alt="Ámbito de calculadora que lee una entrada como fecha o como cálculo" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-web.svg" alt="Ámbito web con historial del navegador y búsqueda" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Calculadora</b>: matemáticas, unidades, cantidades químicas, divisas, aritmética de fechas, zonas horarias y bases numéricas. Launcher detecta el tipo de cálculo automáticamente y admite tipos fijados e historial reproducible</sub></td>
    <td align="center"><sub><b>Web</b>: Marcadores e historial unidos de los perfiles conectados de Firefox y basados en Chromium, ordenados por frecuencia y recencia, además de direcciones directas y búsqueda web</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-characters.svg" alt="Ámbito de caracteres con emoji y símbolos Unicode" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-actions.svg" alt="Menú de acciones contextuales de un resultado" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Caracteres</b>: Búsqueda de emoji en siete idiomas junto a símbolos Unicode de matemáticas, flechas, monedas y tipografía, con variantes de emoji</sub></td>
    <td align="center"><sub><b>Acciones contextuales</b>: Menús de acciones filtrables para abrir, mostrar, copiar rutas, ejecutar en una terminal, fijar o enviar a la papelera</sub></td>
  </tr>
</table>

### Historial del portapapeles

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="Historial del portapapeles con filtros por categoría y vista previa" width="100%">
</p>

- **Tipos variados y vistas previas**: Captura y muestra texto, código, órdenes de shell, imágenes, enlaces, listas de archivos y colores, con filtros por categoría y entradas fijadas.
- **Almacenamiento respetuoso con la privacidad**: Persistencia local en SQLite; los elementos que los gestores de contraseñas marcan como sensibles se conservan solo temporalmente en memoria y nunca se escriben en disco.

### Ajustes

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Ajustes de Remy'a Launcher, página Portapapeles" width="100%">
</p>

Una ventana de ajustes propia cubre el modo de arranque (bajo demanda o arranque rápido precalentado), la política de retención del portapapeles, la visibilidad de las aplicaciones, los perfiles de navegador conectados, las preferencias de búsqueda y vista previa de archivos, las opciones de emoji y el tema Material compartido. Los cambios se guardan a través de Remya Core y se aplican de inmediato.

## ⚡ Rendimiento

**v0.3.0**: Con el arranque rápido, Launcher se abre en 106 ms y mantiene 136 MiB residentes al 0.1% de un núcleo de CPU en reposo, o en 455 ms bajo demanda (mediana de 10 aperturas con 3 pantallas, Intel Core Ultra 7 255H).

## ⌨️ Desarrollo

### Pila tecnológica y arquitectura

- **Flutter**: FVM fija Flutter en `3.50.2`. Launcher usa Material Design 3 Expressive (`material_ui`), controles y tipografía compartidos de `remya_ui`, e iconos de archivos y carpetas de `remya_file_icons`.
- **Rust**: Edición `2024`, gestionado como un espacio de trabajo de Cargo en la raíz del repositorio mediante `rust-toolchain.toml`.
- **Procesos auxiliares y servicios**: Los binarios nativos de Rust se comunican con Flutter por sockets Unix locales e IPC estructurado por stdio; `remya-launcher-clipboard` y `remya-launcher-apps` se ejecutan como servicios de usuario de systemd residentes, mientras que `calculator`, `files` y `web` se lanzan bajo demanda.
- **Wayland**: Ejecutor nativo de GTK enlazado dinámicamente con `gtk-layer-shell` para el panel flotante, el manejo del IME y la ventana sin decoración `--settings`.
- **Integración con Core**: Se conecta a `remya-core` por el D-Bus de sesión (`top.remya.Core1`) mediante los paquetes `remya_client` y `remya_ui`, para temas, fuentes y la persistencia atómica de las preferencias de la aplicación.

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

- **Estructura de directorios**:
  - `lib/main.dart` y `lib/app.dart`: Arranque de la aplicación, análisis de las opciones de la CLI y composición del widget raíz.
  - `lib/features/`: Interfaz, estado y controladores de Flutter organizados por función (`launcher`, `apps`, `windows`, `files`, `web`, `clipboard`, `calculator`, `emoji`, `preview`).
  - `lib/src/rust/`: Crates modulares de Rust (`core`, `apps`, `clipboard`, `calculator`, `files`, `web`).
  - `linux/`: Ejecutor nativo de GTK / `gtk-layer-shell` y metadatos del empaquetado de escritorio.
  - `packaging/aur/`: Recetas de empaquetado AUR para Arch Linux.
  - `showcase/`: Generador de las imágenes SVG adaptativas de la README; consulta [showcase/README.md](../showcase/README.md).
  - `tool/install.py`: Script de ayuda para la instalación XDG y el servicio de usuario de systemd.

### Requisitos y preparación

- FVM con el SDK de Flutter fijado en [`.fvmrc`](../.fvmrc)
- Cadena de herramientas de Rust (edición `2024`) gestionada con `rustup`
- Durante el desarrollo, un checkout hermano `../remya-core` que aporte `packages/remya_client`, `packages/remya_ui` y `packages/remya_file_icons` (los paquetes de release ya compilados no necesitan un checkout hermano del código)
- **Remya Core** instalado y activado en tiempo de ejecución (aporta `dbus-1/services/top.remya.Core1.service` y `top.remya.core.service`)
- Dependencias de ejecución y de compilación nativa en Arch Linux:

| Dependencia                                                                           | Finalidad                                                                      |
|:------------------------------------------------------------------------------------- |:------------------------------------------------------------------------------ |
| `gtk3`, `gtk-layer-shell`, `wayland`, `libxkbcommon`, `fontconfig`                    | Superposición layer-shell de Wayland, ejecutor GTK, entrada y resolución de fuentes |
| `ripgrep`                                                                             | Búsqueda de contenido en el ámbito de archivos                                 |
| `wl-clipboard`                                                                        | Copia al portapapeles de Wayland para acciones de archivos y texto             |
| `clang`, `cmake`, `ninja`, `python`                                                   | Compilación del ejecutor nativo de Linux y herramientas de instalación         |
| `inter-font`, `ttf-jetbrains-mono`, `noto-fonts-emoji`, `noto-fonts-cjk` *(opcional)* | Fuentes predeterminadas de interfaz, monoespaciada, emoji y CJK                |

```bash
fvm install
fvm flutter pub get --enforce-lockfile
```

### Validación e instalación local

```bash
# Formato de Dart, análisis estático y pruebas
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test
python -m unittest tool.test_install

# Formato de Rust, lints y pruebas
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked --workspace

# Compilación de depuración para Linux (mantén secuenciales las compilaciones debug y release)
fvm flutter build linux --debug

# Compilación de release e instalación en los directorios XDG locales
fvm flutter build linux --release
python tool/install.py
```

## 📜 Licencia

Este proyecto se publica bajo la [PolyForm Noncommercial License 1.0.0](../LICENSE). Los avisos de terceros están en `assets/licenses/`.
