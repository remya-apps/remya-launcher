<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remya Launcher">
</p>

<h1 align="center">Remya Launcher</h1>

<h3 align="center">Un lanzador y gestor de portapapeles con Material Design 3 Expressive para Hyprland</h3>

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
  <a href="README.de.md">Deutsch</a> ·
  <strong>Español</strong> ·
  <a href="README.ja.md">日本語</a>
</p>

> [!NOTE]
> **0.1.0 beta** para Hyprland en Linux.

Remy'a Launcher reúne el inicio de aplicaciones, el cambio de ventanas, la búsqueda local, el historial del portapapeles y los cálculos en un único panel pensado para el teclado y creado con Material Design 3 Expressive.

<p align="center">
  <img src="../showcase/search.png" width="820" alt="Resultados de aplicaciones, archivos e historial de navegación en una misma búsqueda">
</p>

## ✨ Características

- **Aplicaciones y ventanas** — Abre aplicaciones instaladas y cambia entre ventanas de Hyprland. Fija las aplicaciones que más usas y accede a las acciones de escritorio desde los resultados.
- **Archivos** — Busca por nombre, ruta o contenido. Previsualiza archivos en el panel y ábrelos, cópialos o fíjalos.
- **Web** — Busca marcadores e historial de los perfiles de Firefox y de navegadores basados en Chromium que elijas conectar. Abre una dirección o busca directamente en la web.
- **Historial del portapapeles** — Recupera textos, imágenes, enlaces, archivos y colores que hayas copiado, y fija las entradas que quieras conservar. Las entradas marcadas como sensibles se guardan temporalmente en memoria.
- **Calculadora** — Evalúa expresiones localmente y convierte unidades, bases numéricas, zonas horarias y cantidades químicas. Copia resultados y recupera cálculos anteriores.
- **Caracteres** — Busca emoji en siete idiomas y encuentra símbolos matemáticos, monetarios y tipográficos. Elige variantes de emoji y copia caracteres.

<p align="center">
  <img src="../showcase/files.png" width="820" alt="Resultados de archivos con una vista previa de la carpeta seleccionada">
</p>

Los ejemplos se generan con las vistas previas de Flutter de Launcher. [Volver a generar las imágenes](../showcase/README.md).

## 🚀 Instalación

### Arch Linux (AUR)

El paquete precompilado instala automáticamente una versión compatible de Remya Core. El paquete de código fuente está disponible como `remya-launcher`.

```bash
paru -S remya-launcher-bin
```

### NixOS

Añade Launcher como entrada del flake, incorpora `inputs.remya-launcher.nixosModules.default` a la lista de módulos del equipo y vuelve a compilar la configuración. El módulo instala Launcher y su versión correspondiente de Remya Core `0.3.0`.

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remyhuang03/remya-launcher/releases/download/v0.1.0/remya-launcher-0.1.0-nix-x86_64.tar.gz";
```

### Instalación manual desde el archivo (Arch Linux x86_64)

Instala primero [Remya Core 0.3.0](https://github.com/remyhuang03/remya-core/releases/tag/v0.3.0) y los paquetes de ejecución. Descarga el archivo de Launcher y `SHA256SUMS` de la [versión 0.1.0](https://github.com/remyhuang03/remya-launcher/releases/tag/v0.1.0) y ejecuta estos comandos en el directorio de descargas.

```bash
sudo pacman -S --needed gtk3 gtk-layer-shell inter-font fontconfig ripgrep wl-clipboard
sha256sum -c SHA256SUMS
tar --zstd -xf remya_launcher-0.1.0-linux-x86_64.tar.zst
cd remya_launcher-0.1.0-linux-x86_64
python tool/install.py
```

## ⌨️ Desarrollo

### Stack tecnológico y arquitectura

- **Frontend**: Flutter y Dart (fijado mediante `.fvmrc` a `3.50.0`) con `material_ui` (Material Design 3 Expressive) y `flutter_svg`.
  - `lib/app.dart` y `lib/main.dart`: composición de la aplicación, manejo de opciones CLI (`--clipboard`, `--settings`, `--preview=...`) y registro de licencias.
  - `lib/features/launcher/`: panel del lanzador, campo de búsqueda, chips de ámbito, filas de resultados y fijados, indicaciones de teclas, tarjeta de calculadora, vista previa de archivos y menú de acciones.
  - `lib/features/clipboard/`: página del portapapeles en vivo, cliente de socket Unix, vistas previas por tipo y acciones del portapapeles.
  - `lib/features/files/`: búsqueda por nombre de archivo, ruta y contenido, acciones de archivo, vistas previas y ajustes.
  - `lib/features/web/`: resultados web, acciones de teclado, configuración de perfiles y el cliente sidecar de Web.
  - `lib/features/preview/`: ejemplos interactivos de diseño ensamblados con controles reutilizables.
- **Backend**: espacio de trabajo Rust (`edition = "2024"`, `resolver = "3"`) en la raíz del repositorio:
  - `lib/src/rust/clipboard/`: demonio observador de portapapeles Wayland (`remya-launcher-clipboard`), persistencia SQLite y servidor IPC.
  - `lib/src/rust/apps/`: índice residente de aplicaciones, consultas de paquetes y acciones de ventanas en Hyprland.
  - `lib/src/rust/calculator/`: evaluación local, autocompletado e historial de la calculadora.
  - `lib/src/rust/files/`: sidecar de Files bajo demanda para búsqueda, vistas previas, acciones e historial opcional.
  - `lib/src/rust/web/`: sidecar de Web bajo demanda con lectores de navegadores, índice SQLite privado y envío al navegador.
  - `lib/src/rust/core/`: crate principal de Rust (reservado para lógica compartida del backend del lanzador).

### Requisitos previos y configuración

Coloca el repositorio clonado de Remya Core junto a este repositorio como `../remya-core` para que Flutter pueda resolver `remya_client` y `remya_ui`. Instala GTK 3, `gtk-layer-shell`, CMake, Ninja, Clang, Python 3, `inter-font`, FVM y el toolchain de Rust indicado en `rust-toolchain.toml`. La búsqueda de contenido en Files usa `ripgrep`, y copiar archivos usa `wl-copy` de `wl-clipboard` en Wayland.

```bash
fvm install
fvm flutter pub get --enforce-lockfile
fvm flutter run -d linux
```

Para inspeccionar una vista previa de diseño desde una compilación debug:

```bash
build/linux/x64/debug/bundle/remya_launcher --preview=files
```

### Validación e instalación local

Ejecuta formateo, análisis estático, pruebas y compilaciones debug y release secuenciales:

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

Instala el paquete release, el acceso directo de escritorio y las unidades de usuario de systemd `top.remya.launcher.clipboard.service` y `top.remya.launcher.apps.service` bajo `$XDG_DATA_HOME`. Calculator, Files y Web se ejecutan bajo demanda.

```bash
python tool/install.py
~/.local/bin/remya_launcher --clipboard
```

Consulta los [atajos de Hyprland](../README.md#hyprland-shortcuts).

## 📜 Licencia

Remya Launcher está licenciado bajo la [PolyForm Noncommercial License 1.0.0](../LICENSE). Los iconos Material Symbols y avisos de terceros se encuentran en `assets/licenses/`.
