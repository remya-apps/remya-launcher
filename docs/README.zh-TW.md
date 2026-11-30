<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remya Launcher">
</p>

<h1 align="center">Remya Launcher</h1>

<h3 align="center">適用於 Hyprland 的 Material Design 3 Expressive 啟動器與剪貼簿管理器</h3>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-Linux%20%7C%20Hyprland-1793D1?style=flat-square&logo=linux&logoColor=white" alt="Platform: Linux | Hyprland">
  <img src="https://img.shields.io/badge/Flutter-3.50.0-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter 3.50.0">
  <img src="https://img.shields.io/badge/Rust-2024-dea584?style=flat-square&logo=rust&logoColor=white" alt="Rust 2024">
  <img src="https://img.shields.io/badge/License-PolyForm%20Noncommercial%201.0.0-4C1?style=flat-square" alt="License: PolyForm Noncommercial 1.0.0">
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

> [!NOTE]
> 適用於 Linux 上 Hyprland 的 **0.1.0 beta** 版。

Remy'a Launcher 將應用程式啟動、視窗切換、本機搜尋、剪貼簿歷史和計算整合到同一個採用 Material Design 3 Expressive 的鍵盤操作面板。

<p align="center">
  <img src="../showcase/search.png" width="820" alt="一次搜尋同時顯示應用程式、檔案及網頁瀏覽記錄">
</p>

## ✨ 功能特色

- **應用程式與視窗** — 啟動已安裝的應用程式並切換開啟的 Hyprland 視窗。釘選常用程式，直接從搜尋結果執行桌面動作。
- **檔案** — 依名稱、路徑或內容尋找檔案。直接在面板預覽，並執行開啟、複製和釘選等動作。
- **網頁** — 搜尋你選擇連接的 Firefox 和 Chromium 系瀏覽器設定檔中的書籤與歷史記錄。也可直接開啟網址或搜尋網頁。
- **剪貼簿歷史** — 尋找並重複使用最近複製的文字、圖片、連結、檔案和色彩，將常用項目釘選。標記為敏感的剪貼簿項目僅暫存於記憶體。
- **計算機** — 在本機計算運算式，轉換單位、進位制、時區和化學量。可複製結果並查看計算記錄。
- **字元** — 以七種語言搜尋表情符號，或查找數學、貨幣和排版符號。可選擇表情變體並複製字元。

<p align="center">
  <img src="../showcase/files.png" width="820" alt="檔案搜尋結果與所選資料夾的預覽">
</p>

展示圖由 Launcher 的 Flutter 預覽算繪。[重新產生展示圖](../showcase/README.md)。

## 🚀 安裝

### Arch Linux（AUR）

預先建置的套件會自動安裝相容的 Remya Core。原始碼套件名稱為 `remya-launcher`。

```bash
paru -S remya-launcher-bin
```

### NixOS

將 Launcher 加為 flake 輸入，將 `inputs.remya-launcher.nixosModules.default` 加入主機模組清單後重新建置。此模組會安裝 Launcher 與搭配的 Remya Core `0.3.0`。

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remyhuang03/remya-launcher/releases/download/v0.1.0/remya-launcher-0.1.0-nix-x86_64.tar.gz";
```

### 手動安裝發行壓縮檔（Arch Linux x86_64）

先安裝 [Remya Core 0.3.0](https://github.com/remyhuang03/remya-core/releases/tag/v0.3.0) 與執行所需的套件。從 [0.1.0 發行頁面](https://github.com/remyhuang03/remya-launcher/releases/tag/v0.1.0) 下載 Launcher 的壓縮檔與 `SHA256SUMS`，在下載目錄執行以下指令。

```bash
sudo pacman -S --needed gtk3 gtk-layer-shell inter-font fontconfig ripgrep wl-clipboard
sha256sum -c SHA256SUMS
tar --zstd -xf remya_launcher-0.1.0-linux-x86_64.tar.zst
cd remya_launcher-0.1.0-linux-x86_64
python tool/install.py
```

## ⌨️ 開發

### 技術堆疊與架構

- **前端**：Flutter & Dart（透過 `.fvmrc` 鎖定為 `3.50.0`），搭配 `material_ui`（Material Design 3 Expressive）與 `flutter_svg`。
  - `lib/app.dart` 與 `lib/main.dart`：應用程式組裝、CLI 旗標處理（`--clipboard`、`--settings`、`--preview=...`）與授權條款註冊。
  - `lib/features/launcher/`：啟動器面板、搜尋欄、範圍 chip、結果與釘選列、按鍵提示、計算機卡片、檔案預覽及動作選單。
  - `lib/features/clipboard/`：即時剪貼簿頁面、Unix socket 用戶端、類型預覽與剪貼簿動作。
  - `lib/features/files/`：檔名、路徑與檔案內容搜尋、檔案動作、預覽及設定。
  - `lib/features/web/`：Web 結果、鍵盤動作、設定檔設定與 Web sidecar 用戶端。
  - `lib/features/preview/`：以可重用控制項組裝的互動式設計範例。
- **後端**：位於儲存庫根目錄的 Rust（`edition = "2024"`，`resolver = "3"`）工作區：
  - `lib/src/rust/clipboard/`：Wayland 剪貼簿監聽常駐程式（`remya-launcher-clipboard`）、SQLite 持久化與 IPC 伺服器。
  - `lib/src/rust/apps/`：常駐應用程式索引、套件查詢與 Hyprland 視窗動作。
  - `lib/src/rust/calculator/`：本機求值、補全與計算機歷史紀錄。
  - `lib/src/rust/files/`：隨選啟動的 Files sidecar，提供搜尋、預覽、動作與選擇性啟用的歷程記錄。
  - `lib/src/rust/web/`：隨選 Web sidecar，包含瀏覽器讀取器、私密 SQLite 索引與瀏覽器分派。
  - `lib/src/rust/core/`：核心 Rust crate（保留用於共用啟動器後端邏輯）。

### 先決條件與環境設定

請將 Remya Core 簽出至與本儲存庫同層級的 `../remya-core`，以便 Flutter 解析 `remya_client` 與 `remya_ui`。請安裝 GTK 3、`gtk-layer-shell`、CMake、Ninja、Clang、Python 3、`inter-font`、FVM，以及 `rust-toolchain.toml` 中指定的 Rust 工具鏈。Files 內容搜尋使用 `ripgrep`，在 Wayland 上複製檔案則使用 `wl-clipboard` 提供的 `wl-copy`。

```bash
fvm install
fvm flutter pub get --enforce-lockfile
fvm flutter run -d linux
```

若要從 Debug 建置檢視設計預覽：

```bash
build/linux/x64/debug/bundle/remya_launcher --preview=files
```

### 驗證與本機安裝

執行格式化檢查、靜態分析、測試以及循序的 Debug／Release 建置：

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

將 Release bundle、桌面進入點以及 `top.remya.launcher.clipboard.service` 與 `top.remya.launcher.apps.service` systemd 使用者單元安裝至 `$XDG_DATA_HOME`。Calculator、Files 與 Web 則採隨選執行。

```bash
python tool/install.py
~/.local/bin/remya_launcher --clipboard
```

請參閱 [Hyprland 快捷鍵設定](../README.md#hyprland-shortcuts)。

## 📜 授權條款

Remya Launcher 採用 [PolyForm Noncommercial License 1.0.0](../LICENSE) 授權。Material Symbols 與第三方聲明包含於 `assets/licenses/` 中。
