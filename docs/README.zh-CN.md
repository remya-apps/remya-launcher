<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Launcher 图标">
</p>

<h1 align="center">Remy'a Launcher</h1>

<h3 align="center">适用于 Hyprland 的 Material Design 3 Expressive 启动器与剪贴板管理器</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="License">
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

面向 **Linux Hyprland** 的键盘优先桌面启动器与剪贴板管理器，使用 **Flutter** 和 **Material Design 3 Expressive** 构建，并由模块化的 **Rust** 服务支撑。它把应用与窗口切换、本地文件搜索、浏览器历史和书签、剪贴板历史、计算，以及表情符号和符号查找，收进一个快速的悬浮面板。

<!-- Insert showcase hero video here (using GitHub assets, local video will not show in GitHub README). -->

> [!WARNING]
> 本软件目前处于 **Beta**，可能存在缺陷或不稳定。功能、行为、CLI 选项和配置接口仍在打磨，并可能发生变化。

## 🚀 安装

### 1a. 通过 AUR 在 Arch Linux 上安装

使用你惯用的 AUR 助手安装预编译包 `remya-launcher-bin`（或用 `remya-launcher` 从源码构建）。安装时会自动拉取兼容的 Remya Core：

```bash
# paru
paru -S remya-launcher-bin

# 或 yay
yay -S remya-launcher-bin
```

### 1b. 通过 flake 在 NixOS x86_64 上安装

把发布用的 flake 加入 NixOS flake 输入。

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.3.0/remya-launcher-0.3.0-nix-x86_64.tar.gz";
```

把 `inputs.remya-launcher.nixosModules.default` 加入系统的 `modules` 列表并重新构建。该模块会连同配套的 Remya Core `0.5.0` 一起安装 Launcher。

### 1c. 从发布归档手动安装（Arch Linux x86_64）

请先安装 [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) 或更高版本，以及下文列出的运行时依赖。从 [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.3.0) 下载 Linux x86_64 发布归档和 `SHA256SUMS`。校验归档后运行随包提供的 `tool/install.py`。

```bash
# 运行时依赖
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# 校验文件校验和
sha256sum -c SHA256SUMS --ignore-missing

# 解压并安装
tar --zstd -xf remya_launcher-0.3.0-linux-x86_64.tar.zst
cd remya_launcher-0.3.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland 配置

把下列快捷键加入 Hyprland 的 Lua 配置（例如 `~/.config/hypr/hyprland.lua`），并按实际安装位置调整可执行文件路径。按下并松开左或右 Super 键即可开关 Launcher，`Super+V` 打开剪贴板历史：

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

在计算器中按 `Ctrl+F`，可选择计算类型，或回到自动识别。

## ✨ 功能特性

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Remy'a Launcher 统一搜索" width="100%">
</p>

- **统一相关度搜索**：把已安装应用、打开的 Hyprland 窗口、本地文件，以及浏览器历史和书签排进同一个列表，并用不同形状的字形区分每类结果。
- **应用与窗口**：启动带桌面操作的桌面应用，在打开的 Hyprland 窗口之间切换，固定常用应用，并从使用习惯和查询关联中学习。
- **Material Design 3 Expressive**：形状、排版、键盘提示，以及浅色/深色方案，通过 Remya Core 在整个 Remya 套件中共用。
- **模块化 Rust 后端**：常驻服务让应用索引和 Wayland 剪贴板捕获保持即时；文件、网页和计算器伴生进程按需运行。

### 搜索范围与操作

<table>
  <tr>
    <td colspan="2" align="center" valign="top">
      <img src="../showcase/images/launcher-files.svg" alt="带内联预览的文件范围" width="100%">
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub><b>文件</b>：按名称、路径或内容搜索，并行遍历目录，使用 Material Icon Theme 图标，并内联预览文件和文件夹，包括 SVG 和栅格图像</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-calculator.svg" alt="将同一输入读作日期或算式的计算器范围" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-web.svg" alt="带浏览器历史和搜索的网页范围" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>计算器</b>：数学、单位、化学量、货币、日期运算、时区和进制。Launcher 会自动识别计算类型，并支持固定类型和可回放的历史</sub></td>
    <td align="center"><sub><b>网页</b>：合并已连接的 Firefox 和基于 Chromium 的配置文件中的书签与历史，按使用频率和新近度排序，并支持直接打开网址和网页搜索</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-characters.svg" alt="带表情符号和 Unicode 符号的字符范围" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-actions.svg" alt="结果的上下文操作菜单" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>字符</b>：以七种语言搜索表情符号，并查找数学、箭头、货币和排版用的 Unicode 符号，支持表情变体</sub></td>
    <td align="center"><sub><b>上下文操作</b>：可筛选的操作菜单，用于打开、在文件管理器中显示、复制路径、在终端中运行、固定或移到回收站</sub></td>
  </tr>
</table>

### 剪贴板历史

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="带分类筛选和预览的剪贴板历史" width="100%">
</p>

- **丰富类型与预览**：捕获并预览文本、代码、shell 命令、图片、链接、文件列表和颜色，带分类筛选和固定条目。
- **注重隐私的存储**：以本地 SQLite 持久化；密码管理器标记为敏感的条目只临时留在内存中，不会写入磁盘。

### 设置

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Remy'a Launcher 设置中的剪贴板页面" width="100%">
</p>

独立的设置窗口涵盖启动方式（按需启动或快速预热启动）、剪贴板保留策略、应用可见性、已连接的浏览器配置文件、文件搜索和预览偏好、表情选项，以及共用的 Material 主题。更改通过 Remya Core 保存并立即生效。

## ⚡ 性能

**v0.3.0**：启用快速启动时，Launcher 在 106 ms 内打开，并在空闲时驻留 136 MiB、占用单核 CPU 的 0.1%；按需打开则为 455 ms（10 次打开的中位数，3 台显示器，Intel Core Ultra 7 255H）。

## ⌨️ 开发

### 技术栈与架构

- **Flutter**：FVM 将 Flutter 固定为 `3.50.2`。Launcher 使用 Material Design 3 Expressive（`material_ui`）、`remya_ui` 的共用控件和排版，以及 `remya_file_icons` 的文件和文件夹图标。
- **Rust**：`2024` edition，在仓库根目录以 Cargo 工作区管理，工具链由 `rust-toolchain.toml` 指定。
- **伴生进程与服务**：原生 Rust 二进制通过本地 Unix 套接字和结构化 stdio IPC 与 Flutter 通信；`remya-launcher-clipboard` 和 `remya-launcher-apps` 作为常驻 systemd 用户服务运行，`calculator`、`files` 和 `web` 按需启动。
- **Wayland**：原生 GTK 运行器动态链接 `gtk-layer-shell`，用于悬浮面板、输入法处理，以及无装饰的 `--settings` 窗口。
- **Core 集成**：通过 `remya_client` 和 `remya_ui` 软件包，经会话 D-Bus（`top.remya.Core1`）连接 `remya-core`，共用主题、字体，并以原子方式持久化应用偏好。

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

- **目录结构**：
  - `lib/main.dart` 与 `lib/app.dart`：应用启动、CLI 标志解析，以及根组件组装。
  - `lib/features/`：按功能划分的 Flutter 界面、状态和控制器（`launcher`、`apps`、`windows`、`files`、`web`、`clipboard`、`calculator`、`emoji`、`preview`）。
  - `lib/src/rust/`：模块化 Rust crate（`core`、`apps`、`clipboard`、`calculator`、`files`、`web`）。
  - `linux/`：原生 GTK / `gtk-layer-shell` 运行器与桌面打包元数据。
  - `packaging/aur/`：Arch Linux AUR 打包配方。
  - `showcase/`：README 自适应 SVG 图片生成器；参见 [showcase/README.md](../showcase/README.md)。
  - `tool/install.py`：XDG 安装与 systemd 用户服务辅助脚本。

### 前置依赖与环境配置

- 已安装 FVM，且 Flutter SDK 由 [`.fvmrc`](../.fvmrc) 固定
- 通过 `rustup` 管理的 Rust 工具链（`2024` edition）
- 开发时在同级目录检出 `../remya-core`，以提供 `packages/remya_client`、`packages/remya_ui` 和 `packages/remya_file_icons`（已编译的发布包不需要同级源码检出）
- 运行时已安装并启用 **Remya Core**（提供 `dbus-1/services/top.remya.Core1.service` 和 `top.remya.core.service`）
- Arch Linux 运行时与原生构建依赖：

| 依赖                                                                                  | 用途                                       |
|:------------------------------------------------------------------------------------- |:------------------------------------------ |
| `gtk3`, `gtk-layer-shell`, `wayland`, `libxkbcommon`, `fontconfig`                    | Wayland layer-shell 悬浮层、GTK 运行器、输入与字体解析 |
| `ripgrep`                                                                             | 文件范围中的文件内容搜索                   |
| `wl-clipboard`                                                                        | 文件和文本操作所用的 Wayland 剪贴板复制    |
| `clang`, `cmake`, `ninja`, `python`                                                   | 原生 Linux 运行器的构建与安装工具          |
| `inter-font`, `ttf-jetbrains-mono`, `noto-fonts-emoji`, `noto-fonts-cjk` *(可选)*     | 默认的界面、等宽、表情和 CJK 字体          |

```bash
fvm install
fvm flutter pub get --enforce-lockfile
```

### 验证与本地安装

```bash
# Dart 格式化、静态分析和测试
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test
python -m unittest tool.test_install

# Rust 格式化、lint 和测试
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked --workspace

# Linux debug 构建（debug 与 release 构建需依次进行）
fvm flutter build linux --debug

# Release 构建并安装到本地 XDG 目录
fvm flutter build linux --release
python tool/install.py
```

## 📜 许可证

本项目以 [PolyForm Noncommercial License 1.0.0](../LICENSE) 发布。第三方声明位于 `assets/licenses/`。
