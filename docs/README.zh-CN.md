<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remya Launcher">
</p>

<h1 align="center">Remya Launcher</h1>

<h3 align="center">适用于 Hyprland 的 Material Design 3 Expressive 启动器与剪贴板管理器</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.0-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter 3.50.0">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?style=flat-square&logo=rust&logoColor=white" alt="Rust 2024">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial%201.0.0-4C1?style=flat-square" alt="License: PolyForm Noncommercial 1.0.0">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <strong>简体中文</strong> ·
  <a href="README.zh-TW.md">繁體中文</a> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

> [!NOTE]
> 适用于 Linux 上 Hyprland 的 **0.1.0 beta** 版。

Remy'a Launcher 将应用启动、窗口切换、本地搜索、剪贴板历史和计算整合在一个采用 Material Design 3 Expressive 的键盘优先面板中。

<p align="center">
  <img src="../showcase/search.png" width="820" alt="一次搜索同时显示应用、文件和浏览历史结果">
</p>

## ✨ 功能特性

- **应用与窗口** — 启动已安装的应用并在打开的 Hyprland 窗口之间切换。固定常用应用，直接从搜索结果访问桌面操作。
- **文件** — 按名称、路径或内容查找文件。在面板内预览文件，并执行打开、复制、固定等操作。
- **网页** — 搜索你选择连接的 Firefox 和 Chromium 系浏览器配置文件中的书签和历史记录。直接打开输入的网址或搜索网页。
- **剪贴板历史** — 查找和复用最近复制的文本、图片、链接、文件和颜色。支持固定常用条目。标记为敏感的内容仅暂存于内存中。
- **计算器** — 在本地计算表达式，转换单位、进制、时区和化学量。支持复制结果与查看计算历史。
- **字符** — 以七种语言搜索表情符号，并查找数学、货币和排版符号。可选择表情变体并复制字符。

<p align="center">
  <img src="../showcase/files.png" width="820" alt="文件搜索结果和所选文件夹的预览">
</p>

展示图由 Launcher 的 Flutter 预览渲染。[重新生成展示图](../showcase/README.md)。

## 🚀 安装

### Arch Linux（AUR）

安装预编译包时会自动安装兼容的 Remya Core。源码包名为 `remya-launcher`。

```bash
paru -S remya-launcher-bin
```

### NixOS

将 Launcher 添加为 flake 输入，把 `inputs.remya-launcher.nixosModules.default` 加入主机的模块列表并重新构建。模块会同时安装 Launcher 和配套的 Remya Core `0.3.0`。

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remyhuang03/remya-launcher/releases/download/v0.1.0/remya-launcher-0.1.0-nix-x86_64.tar.gz";
```

### 手动安装归档包（Arch Linux x86_64）

先安装 [Remya Core 0.3.0](https://github.com/remyhuang03/remya-core/releases/tag/v0.3.0) 和运行依赖。从 [0.1.0 发布页](https://github.com/remyhuang03/remya-launcher/releases/tag/v0.1.0) 下载 Launcher 归档包和 `SHA256SUMS`，在下载目录运行以下命令。

```bash
sudo pacman -S --needed gtk3 gtk-layer-shell inter-font fontconfig ripgrep wl-clipboard
sha256sum -c SHA256SUMS
tar --zstd -xf remya_launcher-0.1.0-linux-x86_64.tar.zst
cd remya_launcher-0.1.0-linux-x86_64
python tool/install.py
```

## ⌨️ 开发

### 技术栈与架构

- **前端**：Flutter & Dart（通过 `.fvmrc` 固定为 `3.50.0`），使用 `material_ui`（Material Design 3 Expressive）与 `flutter_svg`。
  - `lib/app.dart` 与 `lib/main.dart`：应用装配、CLI 参数处理（`--clipboard`、`--settings`、`--preview=...`）及许可证注册。
  - `lib/features/launcher/`：启动器面板、搜索框、范围 chip、结果/置顶行、键帽提示、计算卡片、文件预览与操作菜单。
  - `lib/features/clipboard/`：实时剪贴板页面、Unix 套接字客户端、类型预览与剪贴板操作。
  - `lib/features/files/`：文件名、路径与文件内容搜索、文件操作、预览与设置。
  - `lib/features/web/`：Web 搜索结果、键盘操作、配置设置与 Web 伴生进程客户端。
  - `lib/features/preview/`：基于可复用控件组装的交互式设计示例。
- **后端**：位于仓库根目录的 Rust（`edition = "2024"`，`resolver = "3"`）工作区：
  - `lib/src/rust/clipboard/`：Wayland 剪贴板监听守护进程（`remya-launcher-clipboard`）、SQLite 持久化与 IPC 服务。
  - `lib/src/rust/apps/`：常驻应用索引、软件包查询与 Hyprland 窗口操作。
  - `lib/src/rust/calculator/`：本地求值、补全与计算器历史记录。
  - `lib/src/rust/files/`：按需启动的 Files 伴生进程，提供搜索、预览、操作与按需启用的历史记录。
  - `lib/src/rust/web/`：按需启动的 Web 伴生进程，包含浏览器读取器、私有 SQLite 索引与浏览器分发。
  - `lib/src/rust/core/`：核心 Rust crate（预留用于共享启动器后端逻辑）。

### 前置依赖与环境配置

请将 Remya Core 仓库检出并放置在本仓库同级目录 `../remya-core`，以便 Flutter 解析 `remya_client` 与 `remya_ui`。请确保系统已安装 GTK 3、`gtk-layer-shell`、CMake、Ninja、Clang、Python 3、`inter-font`、FVM 以及 `rust-toolchain.toml` 指定的 Rust 工具链。Files 内容搜索依赖 `ripgrep`，Wayland 下的复制文件功能依赖 `wl-clipboard` 中的 `wl-copy`。

```bash
fvm install
fvm flutter pub get --enforce-lockfile
fvm flutter run -d linux
```

从 Debug 构建产物启动设计预览：

```bash
build/linux/x64/debug/bundle/remya_launcher --preview=files
```

### 验证与本地安装

依次运行格式化检查、静态分析、测试以及 Debug/Release 构建：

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

将 Release 包、桌面入口文件以及 `top.remya.launcher.clipboard.service` 和 `top.remya.launcher.apps.service` systemd 用户单元安装至 `$XDG_DATA_HOME`。Calculator、Files 与 Web 按需运行。

```bash
python tool/install.py
~/.local/bin/remya_launcher --clipboard
```

参阅 [Hyprland 快捷键配置](../README.md#hyprland-shortcuts)。

## 📜 许可证

Remya Launcher 采用 [PolyForm Noncommercial License 1.0.0](../LICENSE) 许可协议。Material Symbols 与第三方声明位于 `assets/licenses/`。
