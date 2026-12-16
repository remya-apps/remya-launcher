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

目的、方法與這次的結果： [效能測試](https://apps.remya.top/zh-TW/docs/launcher/benchmark).

## ⌨️ 開發

技術棧、環境與檢查寫在文件裡：

- [開發](https://apps.remya.top/zh-TW/docs/launcher/development): 技術棧、倉庫結構與檢查
- [設定與內部機制](https://apps.remya.top/zh-TW/docs/launcher/internals): 服務、排序與依賴
- [命令列](https://apps.remya.top/zh-TW/docs/launcher/cli): 參數與入口
- [效能測試](https://apps.remya.top/zh-TW/docs/launcher/benchmark): v0.3.0 的啟動、記憶體與 CPU

## 📜 授權條款

本專案以 [PolyForm Noncommercial License 1.0.0](../LICENSE) 釋出。第三方聲明位於 `assets/licenses/`。
