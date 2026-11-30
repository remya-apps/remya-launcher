<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Remya Launcher">
</p>

<h1 align="center">Remya Launcher</h1>

<h3 align="center">Лаунчер и менеджер буфера обмена в стиле Material Design 3 Expressive для Hyprland</h3>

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
  <strong>Русский</strong> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

> [!NOTE]
> **Бета-версия 0.1.0** для Hyprland на Linux.

Remy'a Launcher объединяет запуск приложений, переключение окон, локальный поиск, историю буфера обмена и вычисления в одной панели с управлением с клавиатуры и интерфейсом Material Design 3 Expressive.

<p align="center">
  <img src="../showcase/search.png" width="820" alt="Приложения, файлы и страницы из истории браузера в результатах одного поиска">
</p>

## ✨ Возможности

- **Приложения и окна** — Запускайте установленные приложения и переключайтесь между открытыми окнами Hyprland. Закрепляйте часто используемые приложения и вызывайте действия из результатов поиска.
- **Файлы** — Ищите по имени, пути или содержимому. Просматривайте файлы прямо в панели, открывайте, копируйте и закрепляйте их.
- **Веб** — Ищите закладки и историю в выбранных профилях Firefox и браузеров на базе Chromium. Можно сразу открыть адрес или выполнить поиск в интернете.
- **История буфера обмена** — Находите недавно скопированные тексты, изображения, ссылки, файлы и цвета и закрепляйте полезные записи. Данные, помеченные как конфиденциальные, временно хранятся в оперативной памяти.
- **Калькулятор** — Вычисляйте выражения локально, переводите единицы, системы счисления, часовые пояса и химические величины. Результаты можно копировать, а к предыдущим вычислениям можно вернуться.
- **Символы** — Ищите эмодзи на семи языках, а также математические, валютные и типографские символы. Выбирайте варианты эмодзи и копируйте нужные знаки.

<p align="center">
  <img src="../showcase/files.png" width="820" alt="Результаты поиска файлов с предпросмотром выбранной папки">
</p>

Изображения созданы с помощью демонстрационных режимов Launcher на Flutter. [Пересоздать изображения](../showcase/README.md).

## 🚀 Установка

### Arch Linux (AUR)

Готовый пакет автоматически устанавливает совместимую версию Remya Core. Пакет для сборки из исходников называется `remya-launcher`.

```bash
paru -S remya-launcher-bin
```

### NixOS

Добавьте Launcher как вход flake, включите `inputs.remya-launcher.nixosModules.default` в список модулей хоста и пересоберите конфигурацию. Модуль установит Launcher и соответствующую версию Remya Core `0.3.0`.

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remyhuang03/remya-launcher/releases/download/v0.1.0/remya-launcher-0.1.0-nix-x86_64.tar.gz";
```

### Ручная установка из архива (Arch Linux x86_64)

Сначала установите [Remya Core 0.3.0](https://github.com/remyhuang03/remya-core/releases/tag/v0.3.0) и пакеты, необходимые для запуска. Скачайте архив Launcher и `SHA256SUMS` со страницы [выпуска 0.1.0](https://github.com/remyhuang03/remya-launcher/releases/tag/v0.1.0) и выполните команды в каталоге загрузки.

```bash
sudo pacman -S --needed gtk3 gtk-layer-shell inter-font fontconfig ripgrep wl-clipboard
sha256sum -c SHA256SUMS
tar --zstd -xf remya_launcher-0.1.0-linux-x86_64.tar.zst
cd remya_launcher-0.1.0-linux-x86_64
python tool/install.py
```

## ⌨️ Разработка

### Стек технологий и архитектура

- **Фронтенд**: Flutter и Dart (версия `3.50.0` зафиксирована в `.fvmrc`) с `material_ui` (Material Design 3 Expressive) и `flutter_svg`.
  - `lib/app.dart` и `lib/main.dart`: композиция приложения, обработка CLI-флагов (`--clipboard`, `--settings`, `--preview=...`) и регистрация лицензий.
  - `lib/features/launcher/`: панель лаунчера, поле поиска, чипы областей, строки результатов и закреплений, подсказки клавиш, карточка калькулятора, предпросмотр файлов и меню действий.
  - `lib/features/clipboard/`: живой экран буфера обмена, клиент Unix-сокета, превью типов и действия с буфером.
  - `lib/features/files/`: поиск по имени файла, пути и содержимому, действия с файлами, предпросмотр и настройки.
  - `lib/features/web/`: веб-результаты, клавиатурные действия, настройки профилей и клиент веб-сайдкара.
  - `lib/features/preview/`: интерактивные примеры дизайна, собранные из переиспользуемых элементов управления.
- **Бэкенд**: рабочее пространство Rust (`edition = "2024"`, `resolver = "3"`) в корне репозитория:
  - `lib/src/rust/clipboard/`: демон-наблюдатель буфера обмена Wayland (`remya-launcher-clipboard`), хранилище SQLite и IPC-сервер.
  - `lib/src/rust/apps/`: резидентный индекс приложений, поиск пакетов и действия с окнами Hyprland.
  - `lib/src/rust/calculator/`: локальные вычисления, автодополнения и история калькулятора.
  - `lib/src/rust/files/`: сайдкар Files по требованию для поиска, предпросмотра, действий и подключаемой истории.
  - `lib/src/rust/web/`: веб-сайткар по требованию с ридерами браузеров, приватным индексом SQLite и запуском в браузере.
  - `lib/src/rust/core/`: базовый крейт Rust (зарезервирован для общей логики бэкенда лаунчера).

### Требования и настройка

Разместите копию репозитория Remya Core рядом с этим репозиторием в `../remya-core`, чтобы Flutter мог разрешить зависимости `remya_client` и `remya_ui`. Установите GTK 3, `gtk-layer-shell`, CMake, Ninja, Clang, Python 3, `inter-font`, FVM и тулчейн Rust из `rust-toolchain.toml`. Поиск по содержимому в Files использует `ripgrep`, а копирование файла в Wayland использует `wl-copy` из `wl-clipboard`.

```bash
fvm install
fvm flutter pub get --enforce-lockfile
fvm flutter run -d linux
```

Запуск превью дизайна из отладочной сборки:

```bash
build/linux/x64/debug/bundle/remya_launcher --preview=files
```

### Проверка и локальная установка

Выполните форматирование, статический анализ, тесты и последовательную сборку debug и release версий:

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

Установите release-пакет, `.desktop`-файл и пользовательские юниты systemd `top.remya.launcher.clipboard.service` и `top.remya.launcher.apps.service` в `$XDG_DATA_HOME`. Калькулятор, Files и Web запускаются по требованию.

```bash
python tool/install.py
~/.local/bin/remya_launcher --clipboard
```

См. [настройку сочетаний клавиш Hyprland](../README.md#hyprland-shortcuts).

## 📜 Лицензия

Remya Launcher распространяется по лицензии [PolyForm Noncommercial License 1.0.0](../LICENSE). Иконки Material Symbols и уведомления о сторонних компонентах находятся в `assets/licenses/`.
