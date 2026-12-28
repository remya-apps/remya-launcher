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
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.4.0/remya-launcher-0.4.0-nix-x86_64.tar.gz";
```

把 `inputs.remya-launcher.nixosModules.default` 加入系统的 `modules` 列表并重新构建。该模块会连同配套的 Remya Core `0.6.0` 一起安装 Launcher。

### 1c. 从发布归档手动安装（Arch Linux x86_64）

请先安装 [Remya Core 0.6.0](https://github.com/remya-apps/remya-core/releases/tag/v0.6.0) 或更高版本，以及下文列出的运行时依赖。从 [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.4.0) 下载 Linux x86_64 发布归档和 `SHA256SUMS`。校验归档后运行随包提供的 `tool/install.py`。

```bash
# 运行时依赖
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# 校验文件校验和
sha256sum -c SHA256SUMS --ignore-missing

# 解压并安装
tar --zstd -xf remya_launcher-0.4.0-linux-x86_64.tar.zst
cd remya_launcher-0.4.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland 配置

在带有 **快捷键** 设置页的构建中，用 `remya_launcher --settings shortcuts` 打开该页，即可为 Launcher、剪贴板和字符指定全局按键。

若要手动配置，把下列绑定加入 Hyprland 的 Lua 配置（例如 `~/.config/hypr/hyprland.lua`），并按实际安装位置调整可执行文件路径。松开任一 Super 键即可开关 Launcher，`Super+V` 打开剪贴板历史。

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

默认情况下，`Ctrl+F` 和 `Ctrl+Shift+F` 会向前和向后循环切换计算器的模式，包括自动识别。

## ✨ 功能特性

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Remy'a Launcher 统一搜索" width="840">
</p>

- **统一相关度搜索**：把已安装应用、打开的 Hyprland 窗口、本地文件，以及浏览器历史和书签排进同一个列表，并用不同形状的字形区分每类结果。
- **应用与窗口**：启动带桌面操作的桌面应用，在打开的 Hyprland 窗口之间切换，固定常用应用，并从使用习惯和查询关联中学习。
- **Material Design 3 Expressive**：形状、排版、键盘提示，以及浅色/深色方案，通过 Remya Core 在整个 Remya 套件中共用。界面跟随 Remya 的语言设置，并支持 20 种语言。
- **模块化 Rust 后端**：常驻服务让应用索引和 Wayland 剪贴板捕获保持即时；文件、网页和计算器伴生进程按需运行。

### 搜索范围与操作

<p align="center">
  <img src="../showcase/images/launcher-files.svg" alt="带内联预览的文件范围" width="930">
</p>

**文件**：按名称、路径或内容搜索，并行遍历目录，使用 Material Icon Theme 图标，并内联预览文件和文件夹，包括 SVG 和栅格图像。

<p align="center">
  <img src="../showcase/images/launcher-calculator.svg" alt="将同一输入读作日期或算式的计算器范围" width="840">
</p>

**计算器**：数学、单位、化学量、货币、日期运算、时区和进制。Launcher 会自动识别计算类型，并支持固定类型和可回放的历史。

<p align="center">
  <img src="../showcase/images/launcher-web.svg" alt="带浏览器历史和搜索的网页范围" width="840">
</p>

**网页**：合并已连接的 Firefox 和基于 Chromium 的配置文件中的书签与历史，按使用频率和新近度排序，并支持直接打开网址和网页搜索。

<p align="center">
  <img src="../showcase/images/launcher-characters.svg" alt="带表情符号和 Unicode 符号的字符范围" width="840">
</p>

**字符**：以七种语言搜索表情符号，并查找数学、箭头、货币和排版用的 Unicode 符号，支持表情变体。

<p align="center">
  <img src="../showcase/images/launcher-actions.svg" alt="结果的上下文操作菜单" width="930">
</p>

**上下文操作**：可筛选的操作菜单，用于打开、在文件管理器中显示、复制路径、在终端中运行、固定或移到回收站。

### 剪贴板历史

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="带分类筛选和预览的剪贴板历史" width="1010">
</p>

- **丰富类型与预览**：捕获并预览文本、代码、shell 命令、图片、链接、文件列表和颜色，带分类筛选和固定条目。
- **注重隐私的存储**：以本地 SQLite 持久化；密码管理器标记为敏感的条目只临时留在内存中，不会写入磁盘。

### 设置

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Remy'a Launcher 设置中的剪贴板页面" width="792">
</p>

Launcher 设置涵盖剪贴板保留、启动方式、应用可见性、浏览器配置文件、文件搜索和预览、表情选项，以及共用的 Material 主题。这些偏好由 Remya Core 保存，更改立即生效。

### 键盘快捷键

<p align="center">
  <img src="../showcase/images/settings-shortcuts.svg" alt="带全局 Hyprland 绑定和可搜索应用内快捷键的 Launcher 设置" width="792">
</p>

- **全局快捷键** 可以开关 Launcher，或直接打开剪贴板或字符。录制器会在其他 Hyprland 操作已使用相同按键时发出警告。
- **应用内快捷键** 可按操作或按键组合搜索。不同搜索范围可以有不同绑定，默认值可单独恢复或一次全部恢复。

## ⚡ 性能

**v0.4.0**：启用快速启动时，Launcher 在 182 ms 内打开，并在空闲时驻留 144 MiB、占用单核 CPU 的 0.1%；按需打开则为 527 ms（10 次打开的中位数，3 台显示器，Intel Core Ultra 7 255H）。

## ⌨️ 开发

技术栈、环境与检查写在文档里：

- [开发](https://apps.remya.top/zh-CN/docs/launcher/development): 技术栈、仓库结构与检查
- [配置与内部机制](https://apps.remya.top/zh-CN/docs/launcher/internals): 服务、排序与依赖
- [命令行](https://apps.remya.top/zh-CN/docs/launcher/cli): 参数与入口
- [性能测试](https://apps.remya.top/zh-CN/docs/launcher/benchmark): 启动、内存与 CPU

## 📜 许可证

本项目以 [PolyForm Noncommercial License 1.0.0](../LICENSE) 发布。第三方声明位于 `assets/licenses/`。
