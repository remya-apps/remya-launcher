<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remya Launcher">
</p>

<h1 align="center">Remya Launcher</h1>

<h3 align="center">Hyprland 向けの Material Design 3 Expressive ランチャー＆クリップボードマネージャー</h3>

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
  <a href="README.es.md">Español</a> ·
  <strong>日本語</strong>
</p>

> [!NOTE]
> Linux の Hyprland 向け **0.1.0 ベータ版**。

Remy'a Launcher は、アプリの起動、ウィンドウの切り替え、ローカル検索、クリップボード履歴、計算を、キーボード操作に適した 1 つのパネルにまとめたランチャーです。UI には Material Design 3 Expressive を採用しています。

<p align="center">
  <img src="../showcase/search.png" width="820" alt="アプリ、ファイル、ブラウザー履歴をまとめて検索した結果">
</p>

## ✨ 機能

- **アプリとウィンドウ** — インストール済みのアプリを起動し、Hyprland で開いているウィンドウを切り替えます。よく使うアプリをピン留めし、検索結果からデスクトップアクションを実行できます。
- **ファイル** — ファイル名、パス、内容で検索できます。パネル内でファイルをプレビューし、開く、コピーする、ピン留めするなどの操作ができます。
- **Web** — 選択した Firefox または Chromium 系ブラウザーのプロファイルから、ブックマークや閲覧履歴を検索できます。入力した URL を開いたり、直接 Web 検索したりすることもできます。
- **クリップボード履歴** — 最近コピーしたテキスト、画像、リンク、ファイル、色を検索して再利用し、よく使う項目をピン留めできます。機密としてマークされた項目は一時的にメモリに保持されます。
- **計算機** — 式をローカルで評価し、単位、基数、タイムゾーン、化学量を変換できます。結果のコピーや過去の計算の呼び出しにも対応します。
- **文字** — 7 言語で絵文字を検索できるほか、数学、通貨、組版の記号も探せます。絵文字のバリエーションを選択し、文字をコピーできます。

<p align="center">
  <img src="../showcase/files.png" width="820" alt="選択したフォルダーのプレビューを表示するファイル検索結果">
</p>

展示画像は Launcher の Flutter プレビューから生成しています。[画像の再生成](../showcase/README.md)。

## 🚀 インストール

### Arch Linux (AUR)

ビルド済みパッケージをインストールすると、互換性のある Remya Core が自動的に導入されます。ソースパッケージ名は `remya-launcher` です。

```bash
paru -S remya-launcher-bin
```

### NixOS

Launcher を flake の入力に追加し、ホストのモジュール一覧に `inputs.remya-launcher.nixosModules.default` を含めて再ビルドします。モジュールは Launcher と対応する Remya Core `0.3.0` を導入します。

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remyhuang03/remya-launcher/releases/download/v0.1.0/remya-launcher-0.1.0-nix-x86_64.tar.gz";
```

### アーカイブから手動でインストール（Arch Linux x86_64）

先に [Remya Core 0.3.0](https://github.com/remyhuang03/remya-core/releases/tag/v0.3.0) と実行時の依存パッケージをインストールします。[0.1.0 のリリース](https://github.com/remyhuang03/remya-launcher/releases/tag/v0.1.0)から Launcher のアーカイブと `SHA256SUMS` をダウンロードし、そのディレクトリで次のコマンドを実行します。

```bash
sudo pacman -S --needed gtk3 gtk-layer-shell inter-font fontconfig ripgrep wl-clipboard
sha256sum -c SHA256SUMS
tar --zstd -xf remya_launcher-0.1.0-linux-x86_64.tar.zst
cd remya_launcher-0.1.0-linux-x86_64
python tool/install.py
```

## ⌨️ 開発

### 技術スタックとアーキテクチャ

- **フロントエンド**：Flutter & Dart（`.fvmrc` で `3.50.0` に固定）、`material_ui`（Material Design 3 Expressive）、`flutter_svg`。
  - `lib/app.dart` ＆ `lib/main.dart`：アプリケーション構成、CLI フラグ処理（`--clipboard`、`--settings`、`--preview=...`）、ライセンス登録。
  - `lib/features/launcher/`：ランチャーパネル、検索フィールド、スコープチップ、結果／ピン留め行、キーキャップヒント、計算カード、ファイルプレビュー、アクションメニュー。
  - `lib/features/clipboard/`：ライブクリップボードページ、Unix ソケットクライアント、種別プレビュー、クリップボードアクション。
  - `lib/features/files/`：ファイル名・パス・内容検索、ファイルアクション、プレビュー、設定。
  - `lib/features/web/`：Web 検索結果、キーボードアクション、プロファイル設定、Web サイドカークライアント。
  - `lib/features/preview/`：再利用可能なコントロールから組み立てられたインタラクティブデザイン例。
- **バックエンド**：リポジトリルートの Rust（`edition = "2024"`、`resolver = "3"`）ワークスペース：
  - `lib/src/rust/clipboard/`：Wayland クリップボードウォッチャーデーモン（`remya-launcher-clipboard`）、SQLite 永続化、IPC サーバー。
  - `lib/src/rust/apps/`：常駐アプリケーションインデックス、パッケージ検索、Hyprland ウィンドウアクション。
  - `lib/src/rust/calculator/`：ローカル評価、補完、電卓履歴。
  - `lib/src/rust/files/`：検索、プレビュー、アクション、オプトイン履歴を担うオンデマンドの Files サイドカー。
  - `lib/src/rust/web/`：ブラウザリーダー、プライベート SQLite インデックス、ブラウザ起動ディスパッチを備えたオンデマンド Web サイドカー。
  - `lib/src/rust/core/`：コア Rust クレート（共有ランチャーバックエンドロジック用に予約）。

### 前提条件とセットアップ

Flutter が `remya_client` と `remya_ui` を解決できるよう、このリポジトリと並べて `../remya-core` として Remya Core のチェックアウトを配置してください。GTK 3、`gtk-layer-shell`、CMake、Ninja、Clang、Python 3、`inter-font`、FVM、および `rust-toolchain.toml` で指定された Rust ツールチェーンをインストールしてください。Files の内容検索には `ripgrep`、Wayland でのファイルコピーには `wl-clipboard` の `wl-copy` を使用します。

```bash
fvm install
fvm flutter pub get --enforce-lockfile
fvm flutter run -d linux
```

デバッグビルドからデザインプレビューを確認するには：

```bash
build/linux/x64/debug/bundle/remya_launcher --preview=files
```

### 検証とローカルインストール

フォーマット、静的解析、テスト、および Debug/Release ビルドを順次実行します：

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

リリースバンドル、デスクトップエントリ、および `top.remya.launcher.clipboard.service` と `top.remya.launcher.apps.service` systemd ユーザーユニットを `$XDG_DATA_HOME` 配下にインストールします。Calculator、Files、Web はオンデマンドで実行されます。

```bash
python tool/install.py
~/.local/bin/remya_launcher --clipboard
```

[Hyprland のキーバインド設定](../README.md#hyprland-shortcuts)を参照してください。

## 📜 ライセンス

Remya Launcher は [PolyForm Noncommercial License 1.0.0](../LICENSE) の下でライセンスされています。Material Symbols およびサードパーティのライセンス表記は `assets/licenses/` に含まれています。
