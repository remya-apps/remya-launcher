<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Launcher 圖示">
</p>

<h1 align="center">Remy'a Launcher</h1>

<h3 align="center">適用於 Hyprland 的 Material Design 3 Expressive 啟動器與剪貼簿管理器</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.2-02569B?logo=flutter" alt="Flutter">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?logo=rust" alt="Rust">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial-blue" alt="License">
</p>

<p align="center">
  <a href="../README.md">English</a> ·
  <a href="README.zh-CN.md">简体中文</a> ·
  <strong>繁體中文</strong> ·
  <a href="README.ru.md">Русский</a> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

面向 **Linux Hyprland**、以鍵盤為先的桌面啟動器與剪貼簿管理器，以 **Flutter** 和 **Material Design 3 Expressive** 打造，並由模組化的 **Rust** 服務支撐。它把應用程式與視窗切換、本機檔案搜尋、瀏覽器歷史和書籤、剪貼簿歷史、計算，以及表情符號和符號查找，收進一個快速的懸浮面板。

<!-- Insert showcase hero video here (using GitHub assets, local video will not show in GitHub README). -->

> [!WARNING]
> 本軟體目前處於 **Beta**，可能有缺陷或不穩定。功能、行為、CLI 選項和設定介面仍在調整，並可能變更。

## 🚀 安裝

### 1a. 透過 AUR 在 Arch Linux 上安裝

使用慣用的 AUR 助手安裝預先建置的套件 `remya-launcher-bin`（或以 `remya-launcher` 從原始碼建置）。安裝時會自動帶入相容的 Remya Core：

```bash
# paru
paru -S remya-launcher-bin

# 或 yay
yay -S remya-launcher-bin
```

### 1b. 透過 flake 在 NixOS x86_64 上安裝

把發行用的 flake 加入 NixOS flake 輸入。

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.3.0/remya-launcher-0.3.0-nix-x86_64.tar.gz";
```

把 `inputs.remya-launcher.nixosModules.default` 加入系統的 `modules` 清單並重新建置。此模組會一併安裝 Launcher 與配套的 Remya Core `0.5.0`。

### 1c. 從發行封存手動安裝（Arch Linux x86_64）

請先安裝 [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) 或更新版本，以及下文列出的執行階段依賴。從 [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.3.0) 下載 Linux x86_64 發行封存和 `SHA256SUMS`。驗證封存後執行隨附的 `tool/install.py`。

```bash
# 執行階段依賴
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# 驗證檔案總和檢查碼
sha256sum -c SHA256SUMS --ignore-missing

# 解壓縮並安裝
tar --zstd -xf remya_launcher-0.3.0-linux-x86_64.tar.zst
cd remya_launcher-0.3.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland 設定

把下列快捷鍵加入 Hyprland 的 Lua 設定（例如 `~/.config/hypr/hyprland.lua`），並依實際安裝位置調整執行檔路徑。按下並放開左或右 Super 鍵即可開關 Launcher，`Super+V` 開啟剪貼簿歷史：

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

在計算機中按 `Ctrl+F`，可選擇計算類型，或回到自動辨識。

## ✨ 功能特色

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Remy'a Launcher 統一搜尋" width="100%">
</p>

- **統一相關度搜尋**：把已安裝的應用程式、開啟的 Hyprland 視窗、本機檔案，以及瀏覽器歷史和書籤排進同一個清單，並用不同形狀的字形區分每類結果。
- **應用程式與視窗**：啟動附帶桌面動作的桌面應用程式，在開啟的 Hyprland 視窗之間切換，釘選常用應用程式，並從使用習慣和查詢關聯中學習。
- **Material Design 3 Expressive**：形狀、排版、鍵盤提示，以及淺色/深色配置，透過 Remya Core 在整個 Remya 套件中共用。
- **模組化 Rust 後端**：常駐服務讓應用程式索引和 Wayland 剪貼簿擷取保持即時；檔案、網頁和計算機附屬行程依需求執行。

### 搜尋範圍與動作

<table>
  <tr>
    <td colspan="2" align="center" valign="top">
      <img src="../showcase/images/launcher-files.svg" alt="帶內嵌預覽的檔案範圍" width="100%">
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub><b>檔案</b>：依名稱、路徑或內容搜尋，平行走訪目錄，使用 Material Icon Theme 圖示，並內嵌預覽檔案和資料夾，包括 SVG 與點陣影像</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-calculator.svg" alt="將同一輸入讀成日期或算式的計算機範圍" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-web.svg" alt="帶瀏覽器歷史和搜尋的網頁範圍" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>計算機</b>：數學、單位、化學量、貨幣、日期運算、時區和進位制。Launcher 會自動辨識計算類型，並支援釘選類型和可重播的歷史</sub></td>
    <td align="center"><sub><b>網頁</b>：合併已連接的 Firefox 和以 Chromium 為基礎的設定檔中的書籤與歷史，依使用頻率和新近度排序，並支援直接開啟網址和網頁搜尋</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-characters.svg" alt="帶表情符號和 Unicode 符號的字元範圍" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-actions.svg" alt="結果的內容動作選單" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>字元</b>：以七種語言搜尋表情符號，並查找數學、箭頭、貨幣和排版用的 Unicode 符號，支援表情變體</sub></td>
    <td align="center"><sub><b>內容動作</b>：可篩選的動作選單，用於開啟、在檔案管理器中顯示、複製路徑、在終端機中執行、釘選或移到垃圾桶</sub></td>
  </tr>
</table>

### 剪貼簿歷史

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="帶分類篩選和預覽的剪貼簿歷史" width="100%">
</p>

- **豐富類型與預覽**：擷取並預覽文字、程式碼、shell 命令、圖片、連結、檔案清單和色彩，帶分類篩選和釘選項目。
- **重視隱私的儲存**：以本機 SQLite 持久化；密碼管理器標記為敏感的項目只暫時留在記憶體中，不會寫入磁碟。

### 設定

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Remy'a Launcher 設定中的剪貼簿頁面" width="100%">
</p>

獨立的設定視窗涵蓋啟動方式（依需求啟動或快速預熱啟動）、剪貼簿保留原則、應用程式可見性、已連接的瀏覽器設定檔、檔案搜尋和預覽偏好、表情選項，以及共用的 Material 主題。變更透過 Remya Core 儲存並立即生效。

## ⚡ 效能

**v0.3.0**：啟用快速啟動時，Launcher 在 106 ms 內開啟，並在閒置時駐留 136 MiB、占用單核 CPU 的 0.1%；依需求開啟則為 455 ms（10 次開啟的中位數，3 台顯示器，Intel Core Ultra 7 255H）。

## ⌨️ 開發

### 技術堆疊與架構

- **Flutter**：FVM 將 Flutter 固定為 `3.50.2`。Launcher 使用 Material Design 3 Expressive（`material_ui`）、`remya_ui` 的共用控制項和排版，以及 `remya_file_icons` 的檔案和資料夾圖示。
- **Rust**：`2024` edition，在儲存庫根目錄以 Cargo 工作區管理，工具鏈由 `rust-toolchain.toml` 指定。
- **附屬行程與服務**：原生 Rust 二進位透過本機 Unix 套接字和結構化 stdio IPC 與 Flutter 通訊；`remya-launcher-clipboard` 和 `remya-launcher-apps` 作為常駐 systemd 使用者服務執行，`calculator`、`files` 和 `web` 依需求啟動。
- **Wayland**：原生 GTK 執行器動態連結 `gtk-layer-shell`，用於懸浮面板、輸入法處理，以及無裝飾的 `--settings` 視窗。
- **Core 整合**：透過 `remya_client` 和 `remya_ui` 套件，經工作階段 D-Bus（`top.remya.Core1`）連接 `remya-core`，共用主題、字型，並以原子方式持久化應用程式偏好。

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

- **目錄結構**：
  - `lib/main.dart` 與 `lib/app.dart`：應用程式啟動、CLI 旗標解析，以及根元件組裝。
  - `lib/features/`：依功能劃分的 Flutter 介面、狀態和控制器（`launcher`、`apps`、`windows`、`files`、`web`、`clipboard`、`calculator`、`emoji`、`preview`）。
  - `lib/src/rust/`：模組化 Rust crate（`core`、`apps`、`clipboard`、`calculator`、`files`、`web`）。
  - `linux/`：原生 GTK / `gtk-layer-shell` 執行器與桌面封裝中繼資料。
  - `packaging/aur/`：Arch Linux AUR 封裝配方。
  - `showcase/`：README 自適應 SVG 圖片產生器；參見 [showcase/README.md](../showcase/README.md)。
  - `tool/install.py`：XDG 安裝與 systemd 使用者服務輔助指令碼。

### 前置依賴與環境設定

- 已安裝 FVM，且 Flutter SDK 由 [`.fvmrc`](../.fvmrc) 固定
- 透過 `rustup` 管理的 Rust 工具鏈（`2024` edition）
- 開發時在同層目錄檢出 `../remya-core`，以提供 `packages/remya_client`、`packages/remya_ui` 和 `packages/remya_file_icons`（已編譯的發行包不需要同層的原始碼檢出）
- 執行時已安裝並啟用 **Remya Core**（提供 `dbus-1/services/top.remya.Core1.service` 和 `top.remya.core.service`）
- Arch Linux 執行階段與原生建置依賴：

| 依賴                                                                                  | 用途                                       |
|:------------------------------------------------------------------------------------- |:------------------------------------------ |
| `gtk3`, `gtk-layer-shell`, `wayland`, `libxkbcommon`, `fontconfig`                    | Wayland layer-shell 懸浮層、GTK 執行器、輸入與字型解析 |
| `ripgrep`                                                                             | 檔案範圍中的檔案內容搜尋                   |
| `wl-clipboard`                                                                        | 檔案和文字動作用的 Wayland 剪貼簿複製      |
| `clang`, `cmake`, `ninja`, `python`                                                   | 原生 Linux 執行器的建置與安裝工具          |
| `inter-font`, `ttf-jetbrains-mono`, `noto-fonts-emoji`, `noto-fonts-cjk` *(選用)*     | 預設的介面、等寬、表情和 CJK 字型          |

```bash
fvm install
fvm flutter pub get --enforce-lockfile
```

### 驗證與本機安裝

```bash
# Dart 格式化、靜態分析和測試
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test
python -m unittest tool.test_install

# Rust 格式化、lint 和測試
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked --workspace

# Linux debug 建置（debug 與 release 建置需依序進行）
fvm flutter build linux --debug

# Release 建置並安裝到本機 XDG 目錄
fvm flutter build linux --release
python tool/install.py
```

## 📜 授權條款

本專案以 [PolyForm Noncommercial License 1.0.0](../LICENSE) 釋出。第三方聲明位於 `assets/licenses/`。
