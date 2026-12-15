<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remy'a Launcher のアイコン">
</p>

<h1 align="center">Remy'a Launcher</h1>

<h3 align="center">Hyprland 向けの Material Design 3 Expressive ランチャー＆クリップボードマネージャー</h3>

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
  <a href="README.es.md">Español</a> ·
  <strong>日本語</strong>
</p>

**Linux Hyprland** 向けの、キーボード操作を第一とするデスクトップランチャー兼クリップボードマネージャーです。**Flutter** と **Material Design 3 Expressive** で作られ、モジュール化された **Rust** サービスが支えます。アプリケーションとウィンドウの切り替え、ローカルファイル検索、ブラウザーの履歴とブックマーク、クリップボード履歴、計算、絵文字と記号の検索を、1 つの速いオーバーレイパネルにまとめます。

<!-- Insert showcase hero video here (using GitHub assets, local video will not show in GitHub README). -->

> [!WARNING]
> このソフトウェアは現在 **ベータ** であり、不具合や不安定さがある場合があります。機能、挙動、CLI オプション、設定インターフェースはなお調整中で、変更されることがあります。

## 🚀 インストール

### 1a. AUR から Arch Linux へインストール

お好みの AUR ヘルパーでビルド済みパッケージ `remya-launcher-bin` をインストールします（ソースからビルドする場合は `remya-launcher`）。互換性のある Remya Core は自動的に取り込まれます。

```bash
# paru
paru -S remya-launcher-bin

# または yay
yay -S remya-launcher-bin
```

### 1b. flake から NixOS x86_64 へインストール

リリース用 flake を NixOS flake の inputs に追加します。

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.3.0/remya-launcher-0.3.0-nix-x86_64.tar.gz";
```

`inputs.remya-launcher.nixosModules.default` をシステムの `modules` リストに追加して再ビルドします。このモジュールは、対応する Remya Core `0.5.0` と一緒に Launcher をインストールします。

### 1c. リリースアーカイブからの手動インストール（Arch Linux x86_64）

先に [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) 以降と、下記の実行時依存関係をインストールします。[Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.3.0) から Linux x86_64 のリリースアーカイブと `SHA256SUMS` をダウンロードします。アーカイブを検証してから、同梱の `tool/install.py` を実行します。

```bash
# 実行時依存関係
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# ファイルのチェックサムを検証
sha256sum -c SHA256SUMS --ignore-missing

# 展開してインストール
tar --zstd -xf remya_launcher-0.3.0-linux-x86_64.tar.zst
cd remya_launcher-0.3.0-linux-x86_64
python tool/install.py
```

### 2. Hyprland の設定

次のキーバインドを Hyprland の Lua 設定（例: `~/.config/hypr/hyprland.lua`）に追加し、実行ファイルのパスをインストール先に合わせて調整します。左右どちらかの Super キーを押して離すと Launcher が切り替わり、`Super+V` でクリップボード履歴が開きます。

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

計算機では `Ctrl+F` を押すと、計算の種類を選ぶか、自動判定に戻せます。

## ✨ 機能

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Remy'a Launcher の統合検索" width="100%">
</p>

- **統合関連度検索**: インストール済みアプリケーション、開いている Hyprland ウィンドウ、ローカルファイル、ブラウザーの履歴とブックマークを 1 つのリストに並べ、結果の種類ごとに形の違うグリフで区別します。
- **アプリとウィンドウ**: デスクトップアクション付きでデスクトップアプリケーションを起動し、開いている Hyprland ウィンドウを切り替え、よく使うアプリをピン留めし、使用習慣とクエリとの親和から学習します。
- **Material Design 3 Expressive**: 形状、タイポグラフィ、キーボードヒント、ライト/ダークの配色を、Remya Core を通じて Remya スイート全体で共有します。
- **モジュール化された Rust バックエンド**: 常駐サービスがアプリの索引と Wayland クリップボードの取得を即座に保ち、ファイル、ウェブ、計算機のサイドカーは必要時に起動します。

### 検索スコープとアクション

<table>
  <tr>
    <td colspan="2" align="center" valign="top">
      <img src="../showcase/images/launcher-files.svg" alt="インラインプレビュー付きのファイルスコープ" width="100%">
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub><b>ファイル</b>: 名前、パス、内容で検索し、ディレクトリを並列に走査し、Material Icon Theme のアイコンと、ファイルおよびフォルダーのインラインプレビュー（SVG とラスター画像を含む）を表示します</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-calculator.svg" alt="同じ入力を日付または数式として読む計算機スコープ" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-web.svg" alt="ブラウザー履歴と検索付きのウェブスコープ" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>計算機</b>: 数式、単位、化学量、通貨、日付の計算、タイムゾーン、基数。Launcher は計算の種類を自動で判定し、固定した種類と再生できる履歴に対応します</sub></td>
    <td align="center"><sub><b>ウェブ</b>: 接続した Firefox と Chromium ベースのプロファイルのブックマークと履歴を、使用頻度と新しさでまとめて並べ、URL を直接開く操作とウェブ検索にも対応します</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-characters.svg" alt="絵文字と Unicode 記号付きの文字スコープ" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-actions.svg" alt="結果のコンテキストアクションメニュー" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>文字</b>: 7 言語の多言語絵文字検索に加え、数学、矢印、通貨、組版向けの Unicode 記号と、絵文字のバリエーション</sub></td>
    <td align="center"><sub><b>コンテキストアクション</b>: 開く、表示する、パスをコピーする、ターミナルで実行する、ピン留めする、ゴミ箱へ移すための、絞り込みできるアクションメニュー</sub></td>
  </tr>
</table>

### クリップボード履歴

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="カテゴリフィルターとプレビュー付きのクリップボード履歴" width="100%">
</p>

- **豊富な種類とプレビュー**: テキスト、コード、シェルコマンド、画像、リンク、ファイル一覧、色を取得してプレビューし、カテゴリフィルターとピン留めした項目を備えます。
- **プライバシーに配慮した保存**: ローカルの SQLite に永続化します。パスワードマネージャーが機密と印を付けた項目はメモリに一時的に保持するだけで、ディスクには書き込みません。

### 設定

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Remy'a Launcher の設定、クリップボードのページ" width="100%">
</p>

専用の設定ウィンドウでは、起動モード（必要時の起動、または高速な事前起動）、クリップボードの保持方針、アプリケーションの表示、接続したブラウザープロファイル、ファイル検索とプレビューの設定、絵文字のオプション、共有の Material テーマを扱います。変更は Remya Core を通じて保存され、すぐに適用されます。

## ⚡ パフォーマンス

**v0.3.0**: 高速起動では Launcher が 106 ms で開き、アイドル時は 136 MiB を常駐させ CPU 1 コアの 0.1% を使います。必要時の起動では 455 ms です（ディスプレイ 3 台、Intel Core Ultra 7 255H で 10 回開いた中央値）。

## ⌨️ 開発

### 技術スタックとアーキテクチャ

- **Flutter**: FVM は Flutter を `3.50.2` に固定します。Launcher は Material Design 3 Expressive（`material_ui`）、`remya_ui` の共有コントロールとタイポグラフィ、`remya_file_icons` のファイルおよびフォルダーアイコンを使います。
- **Rust**: `2024` edition。リポジトリルートの Cargo ワークスペースとして管理し、`rust-toolchain.toml` を使います。
- **サイドカーとサービス**: ネイティブの Rust バイナリは、ローカルの Unix ソケットと構造化された stdio IPC で Flutter と通信します。`remya-launcher-clipboard` と `remya-launcher-apps` は常駐の systemd ユーザーサービスとして動き、`calculator`、`files`、`web` は必要時に起動します。
- **Wayland**: ネイティブの GTK ランナーを `gtk-layer-shell` に動的リンクし、浮遊オーバーレイ、IME 処理、装飾のない `--settings` ウィンドウを担います。
- **Core との統合**: `remya_client` と `remya_ui` パッケージを通じ、セッション D-Bus（`top.remya.Core1`）で `remya-core` に接続し、共有テーマ、フォント、アプリ設定のアトミックな永続化を使います。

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

- **ディレクトリ構成**:
  - `lib/main.dart` と `lib/app.dart`: アプリケーションの起動、CLI フラグの解析、ルートウィジェットの組み立て。
  - `lib/features/`: 機能ごとの Flutter UI、状態、コントローラー（`launcher`、`apps`、`windows`、`files`、`web`、`clipboard`、`calculator`、`emoji`、`preview`）。
  - `lib/src/rust/`: モジュール化された Rust クレート（`core`、`apps`、`clipboard`、`calculator`、`files`、`web`）。
  - `linux/`: ネイティブの GTK / `gtk-layer-shell` ランナーとデスクトップ向けパッケージのメタデータ。
  - `packaging/aur/`: Arch Linux の AUR パッケージレシピ。
  - `showcase/`: README 用の適応 SVG 画像ジェネレーター。詳しくは [showcase/README.md](../showcase/README.md)。
  - `tool/install.py`: XDG インストールと systemd ユーザーサービスのための補助スクリプト。

### 前提条件とセットアップ

- [`.fvmrc`](../.fvmrc) で Flutter SDK を固定した FVM
- `rustup` で管理する Rust ツールチェーン（`2024` edition）
- 開発中は、`packages/remya_client`、`packages/remya_ui`、`packages/remya_file_icons` を提供する兄弟チェックアウト `../remya-core`（コンパイル済みのリリースバンドルに兄弟のソースチェックアウトは不要）
- 実行時にインストールされ有効化された **Remya Core**（`dbus-1/services/top.remya.Core1.service` と `top.remya.core.service` を提供）
- Arch Linux の実行時依存関係とネイティブビルド依存関係:

| 依存関係                                                                              | 用途                                                                 |
|:------------------------------------------------------------------------------------- |:-------------------------------------------------------------------- |
| `gtk3`, `gtk-layer-shell`, `wayland`, `libxkbcommon`, `fontconfig`                    | Wayland layer-shell のオーバーレイ、GTK ランナー、入力、フォント解決 |
| `ripgrep`                                                                             | ファイルスコープでのファイル内容検索                                 |
| `wl-clipboard`                                                                        | ファイルとテキストの操作で使う Wayland クリップボードへのコピー      |
| `clang`, `cmake`, `ninja`, `python`                                                   | ネイティブ Linux ランナーのビルドとインストール用ツール              |
| `inter-font`, `ttf-jetbrains-mono`, `noto-fonts-emoji`, `noto-fonts-cjk` *(任意)*     | 既定の表示、等幅、絵文字、CJK フォント                               |

```bash
fvm install
fvm flutter pub get --enforce-lockfile
```

### 検証とローカルインストール

```bash
# Dart の整形、静的解析、テスト
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test
python -m unittest tool.test_install

# Rust の整形、リント、テスト
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked --workspace

# Linux の debug ビルド（debug と release のビルドは順番に行う）
fvm flutter build linux --debug

# Release ビルドとローカルの XDG ディレクトリへのインストール
fvm flutter build linux --release
python tool/install.py
```

## 📜 ライセンス

このプロジェクトは [PolyForm Noncommercial License 1.0.0](../LICENSE) の下で公開しています。サードパーティの表記は `assets/licenses/` にあります。
