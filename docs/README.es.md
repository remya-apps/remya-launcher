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
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.4.0/remya-launcher-0.4.0-nix-x86_64.tar.gz";
```

Añade `inputs.remya-launcher.nixosModules.default` a la lista `modules` del sistema y reconstruye. El módulo instala Launcher junto con su Remya Core correspondiente `0.6.0`.

### 1c. Instalación manual desde el archivo de la versión (Arch Linux x86_64)

Instala primero [Remya Core 0.6.0](https://github.com/remya-apps/remya-core/releases/tag/v0.6.0) o posterior y las dependencias de ejecución indicadas más abajo. Descarga el archivo de la versión para Linux x86_64 y `SHA256SUMS` desde [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.4.0). Verifica el archivo y ejecuta el `tool/install.py` incluido.

```bash
# Dependencias de ejecución
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# Verificar la suma de comprobación
sha256sum -c SHA256SUMS --ignore-missing

# Extraer e instalar
tar --zstd -xf remya_launcher-0.4.0-linux-x86_64.tar.zst
cd remya_launcher-0.4.0-linux-x86_64
python tool/install.py
```

### 2. Configuración de Hyprland

En las compilaciones con la página de ajustes **Atajos**, ábrela con `remya_launcher --settings shortcuts` para asignar teclas globales a Launcher, Portapapeles y Caracteres.

Para la configuración manual, añade estas asignaciones a la configuración Lua de Hyprland (por ejemplo, `~/.config/hypr/hyprland.lua`) y ajusta la ruta del ejecutable según tu instalación. Soltar cualquiera de las teclas Super alterna Launcher, y `Super+V` abre el historial del portapapeles.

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

De forma predeterminada, `Ctrl+F` y `Ctrl+Shift+F` recorren hacia delante y hacia atrás los modos de la calculadora, incluida la detección automática.

## ✨ Características

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Búsqueda unificada de Remy'a Launcher" width="840">
</p>

- **Búsqueda unificada por relevancia**: Ordena en una sola lista las aplicaciones instaladas, las ventanas abiertas de Hyprland, los archivos locales y el historial y los marcadores del navegador, con glifos de forma distinta para cada tipo de resultado.
- **Aplicaciones y ventanas**: Lanza aplicaciones de escritorio con sus acciones, cambia entre ventanas abiertas de Hyprland, mantiene fijas las aplicaciones frecuentes y aprende de los hábitos de uso y de la afinidad con la consulta.
- **Material Design 3 Expressive**: Formas, tipografía, indicaciones de teclado y esquemas de color claro/oscuro compartidos en toda la suite Remya a través de Remya Core. La interfaz sigue el ajuste de idioma de Remya y admite 20 configuraciones regionales.
- **Backends modulares en Rust**: Los servicios residentes hacen inmediatas la indexación de aplicaciones y la captura del portapapeles de Wayland, mientras que los procesos auxiliares de archivos, web y calculadora arrancan bajo demanda.

### Ámbitos de búsqueda y acciones

<p align="center">
  <img src="../showcase/images/launcher-files.svg" alt="Ámbito de archivos con vista previa en línea" width="930">
</p>

**Archivos**: Búsqueda por nombre, ruta o contenido con recorridos de directorios en paralelo, iconos de Material Icon Theme y vistas previas en línea de archivos y carpetas, incluidas imágenes SVG y de mapa de bits.

<p align="center">
  <img src="../showcase/images/launcher-calculator.svg" alt="Ámbito de calculadora que lee una entrada como fecha o como cálculo" width="840">
</p>

**Calculadora**: matemáticas, unidades, cantidades químicas, divisas, aritmética de fechas, zonas horarias y bases numéricas. Launcher detecta el tipo de cálculo automáticamente y admite tipos fijados e historial reproducible.

<p align="center">
  <img src="../showcase/images/launcher-web.svg" alt="Ámbito web con historial del navegador y búsqueda" width="840">
</p>

**Web**: Marcadores e historial unidos de los perfiles conectados de Firefox y basados en Chromium, ordenados por frecuencia y recencia, además de direcciones directas y búsqueda web.

<p align="center">
  <img src="../showcase/images/launcher-characters.svg" alt="Ámbito de caracteres con emoji y símbolos Unicode" width="840">
</p>

**Caracteres**: Búsqueda de emoji en siete idiomas junto a símbolos Unicode de matemáticas, flechas, monedas y tipografía, con variantes de emoji.

<p align="center">
  <img src="../showcase/images/launcher-actions.svg" alt="Menú de acciones contextuales de un resultado" width="930">
</p>

**Acciones contextuales**: Menús de acciones filtrables para abrir, mostrar, copiar rutas, ejecutar en una terminal, fijar o enviar a la papelera.

### Historial del portapapeles

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="Historial del portapapeles con filtros por categoría y vista previa" width="1010">
</p>

- **Tipos variados y vistas previas**: Captura y muestra texto, código, órdenes de shell, imágenes, enlaces, listas de archivos y colores, con filtros por categoría y entradas fijadas.
- **Almacenamiento respetuoso con la privacidad**: Persistencia local en SQLite; los elementos que los gestores de contraseñas marcan como sensibles se conservan solo temporalmente en memoria y nunca se escriben en disco.

### Ajustes

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Ajustes de Remy'a Launcher, página Portapapeles" width="792">
</p>

Los ajustes de Launcher cubren la retención del portapapeles, el modo de arranque, la visibilidad de las aplicaciones, los perfiles de navegador, la búsqueda y vista previa de archivos, las opciones de emoji y el tema Material compartido. Remya Core guarda estas preferencias y los cambios se aplican de inmediato.

### Atajos de teclado

<p align="center">
  <img src="../showcase/images/settings-shortcuts.svg" alt="Ajustes de Launcher con asignaciones globales de Hyprland y atajos internos buscables" width="792">
</p>

- **Atajos globales** pueden alternar Launcher o abrir directamente el Portapapeles o Caracteres. El grabador avisa cuando otra acción de Hyprland ya usa las mismas teclas.
- **Atajos en la aplicación** se pueden buscar por acción o combinación de teclas. Las asignaciones pueden diferir entre ámbitos de búsqueda, y los valores predeterminados se pueden restaurar uno a uno o todos a la vez.

## ⚡ Rendimiento

**v0.4.0**: Con el arranque rápido, Launcher se abre en 182 ms y mantiene 144 MiB residentes al 0.1% de un núcleo de CPU en reposo, o en 527 ms bajo demanda (mediana de 10 aperturas con 3 pantallas, Intel Core Ultra 7 255H).

## ⌨️ Desarrollo

La pila, la preparación y las comprobaciones están en la documentación:

- [Desarrollo](https://apps.remya.top/es/docs/launcher/development): pila, diseño del repositorio y comprobaciones
- [Configuración e internos](https://apps.remya.top/es/docs/launcher/internals): servicios, ordenación y dependencias
- [Línea de comandos](https://apps.remya.top/es/docs/launcher/cli): opciones y entradas
- [Evaluación](https://apps.remya.top/es/docs/launcher/benchmark): arranque, memoria y CPU

## 📜 Licencia

Este proyecto se publica bajo la [PolyForm Noncommercial License 1.0.0](../LICENSE). Los avisos de terceros están en `assets/licenses/`.
