<p align="center">
  <img src="../assets/icons/app_icon-full.svg" width="128" alt="Значок Remy'a Launcher">
</p>

<h1 align="center">Remy'a Launcher</h1>

<h3 align="center">Лаунчер и менеджер буфера обмена в стиле Material Design 3 Expressive для Hyprland</h3>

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
  <strong>Русский</strong> ·
  <a href="README.de.md">Deutsch</a> ·
  <a href="README.es.md">Español</a> ·
  <a href="README.ja.md">日本語</a>
</p>

Клавиатурный лаунчер и менеджер буфера обмена для **Linux Hyprland**, собранный на **Flutter** и **Material Design 3 Expressive** и опирающийся на модульные службы **Rust**. Он собирает переключение приложений и окон, локальный поиск файлов, историю и закладки браузера, историю буфера обмена, вычисления, а также поиск эмодзи и символов в одной быстрой накладной панели.

<!-- Insert showcase hero video here (using GitHub assets, local video will not show in GitHub README). -->

> [!WARNING]
> Эта программа сейчас в состоянии **Beta** и может содержать ошибки или работать нестабильно. Возможности, поведение, параметры CLI и интерфейсы конфигурации ещё дорабатываются и могут измениться.

## 🚀 Установка

### 1a. Arch Linux через AUR

Установите готовый пакет `remya-launcher-bin` (или соберите из исходников пакет `remya-launcher`) удобным помощником AUR. Совместимый Remya Core подтянется автоматически:

```bash
# paru
paru -S remya-launcher-bin

# или yay
yay -S remya-launcher-bin
```

### 1b. NixOS x86_64 через flake

Добавьте flake выпуска во входы flake NixOS.

```nix
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.3.0/remya-launcher-0.3.0-nix-x86_64.tar.gz";
```

Добавьте `inputs.remya-launcher.nixosModules.default` в список `modules` системы и пересоберите её. Модуль устанавливает Launcher вместе с соответствующим Remya Core `0.5.0`.

### 1c. Ручная установка из архива выпуска (Arch Linux x86_64)

Сначала установите [Remya Core 0.5.0](https://github.com/remya-apps/remya-core/releases/tag/v0.5.0) или новее и перечисленные ниже зависимости времени выполнения. Скачайте архив выпуска для Linux x86_64 и `SHA256SUMS` со страницы [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.3.0). Проверьте архив и запустите входящий в него `tool/install.py`.

```bash
# Зависимости времени выполнения
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# Проверить контрольную сумму файла
sha256sum -c SHA256SUMS --ignore-missing

# Распаковать и установить
tar --zstd -xf remya_launcher-0.3.0-linux-x86_64.tar.zst
cd remya_launcher-0.3.0-linux-x86_64
python tool/install.py
```

### 2. Настройка Hyprland

Добавьте следующие сочетания клавиш в конфигурацию Hyprland на Lua (например, `~/.config/hypr/hyprland.lua`) и поправьте путь к исполняемому файлу под свою установку. Нажатие и отпускание левой или правой клавиши Super переключает Launcher, а `Super+V` открывает историю буфера обмена:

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

В калькуляторе `Ctrl+F` выбирает тип вычисления или возвращает автоматическое определение.

## ✨ Возможности

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Единый поиск Remy'a Launcher" width="100%">
</p>

- **Единый поиск по релевантности**: Выстраивает в одном списке установленные приложения, открытые окна Hyprland, локальные файлы, а также историю и закладки браузера; глифы разной формы отличают каждый вид результата.
- **Приложения и окна**: Запускает приложения рабочего стола с их действиями, переключается между открытыми окнами Hyprland, держит частые приложения закреплёнными и учится на привычках использования и близости к запросу.
- **Material Design 3 Expressive**: Формы, типографика, подсказки клавиш и светлая/тёмная схемы, общие для всего набора Remya через Remya Core.
- **Модульные серверы на Rust**: Постоянные службы держат индексацию приложений и захват буфера обмена Wayland мгновенными, а сопроводительные процессы файлов, веба и калькулятора запускаются по запросу.

### Области поиска и действия

<table>
  <tr>
    <td colspan="2" align="center" valign="top">
      <img src="../showcase/images/launcher-files.svg" alt="Область файлов со встроенным предпросмотром" width="100%">
    </td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub><b>Файлы</b>: Поиск по имени, пути или содержимому с параллельным обходом каталогов, значками Material Icon Theme и встроенным предпросмотром файлов и папок, включая изображения SVG и растровые изображения</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-calculator.svg" alt="Область калькулятора, которая читает один ввод как дату или как выражение" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-web.svg" alt="Веб-область с историей браузера и поиском" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Калькулятор</b>: математика, единицы, химические величины, валюта, арифметика дат, часовые пояса и системы счисления. Launcher определяет тип вычисления автоматически и поддерживает закреплённые типы и воспроизводимую историю</sub></td>
    <td align="center"><sub><b>Веб</b>: Объединённые закладки и история подключённых профилей Firefox и браузеров на базе Chromium, упорядоченные по частоте и свежести, плюс прямой адрес и веб-поиск</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-characters.svg" alt="Область символов с эмодзи и символами Unicode" width="100%">
    </td>
    <td width="50%" align="center" valign="top">
      <img src="../showcase/images/launcher-actions.svg" alt="Меню контекстных действий результата" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub><b>Символы</b>: Многоязычный поиск эмодзи на семи языках рядом с символами Unicode для математики, стрелок, валют и типографики, с вариантами эмодзи</sub></td>
    <td align="center"><sub><b>Контекстные действия</b>: Фильтруемые меню действий, чтобы открыть, показать, скопировать путь, запустить в терминале, закрепить или переместить в корзину</sub></td>
  </tr>
</table>

### История буфера обмена

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="История буфера обмена с фильтрами категорий и предпросмотром" width="100%">
</p>

- **Разные типы и предпросмотр**: Захватывает и показывает текст, код, команды оболочки, изображения, ссылки, списки файлов и цвета, с фильтрами категорий и закреплёнными записями.
- **Хранение с учётом приватности**: Локальная база SQLite; записи, которые менеджеры паролей помечают как конфиденциальные, ненадолго остаются только в памяти и никогда не записываются на диск.

### Настройки

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Настройки Remy'a Launcher, страница буфера обмена" width="100%">
</p>

Отдельное окно настроек охватывает режим запуска (по запросу или быстрый прогретый запуск), политику хранения буфера обмена, видимость приложений, подключённые профили браузера, параметры поиска и предпросмотра файлов, параметры эмодзи и общую тему Material. Изменения сохраняются через Remya Core и применяются сразу.

## ⚡ Производительность

**v0.3.0**: При быстром запуске Launcher открывается за 106 ms и в простое держит 136 MiB при 0.1% одного ядра CPU, либо за 455 ms по запросу (медиана 10 открытий на 3 дисплеях, Intel Core Ultra 7 255H).

## ⌨️ Разработка

### Стек и архитектура

- **Flutter**: FVM фиксирует Flutter на `3.50.2`. Launcher использует Material Design 3 Expressive (`material_ui`), общие элементы управления и типографику из `remya_ui` и значки файлов и папок из `remya_file_icons`.
- **Rust**: Редакция `2024`, рабочее пространство Cargo в корне репозитория, набор инструментов задаёт `rust-toolchain.toml`.
- **Сопроводительные процессы и службы**: Нативные двоичные файлы Rust общаются с Flutter через локальные сокеты Unix и структурированный IPC по stdio; `remya-launcher-clipboard` и `remya-launcher-apps` работают как постоянные пользовательские службы systemd, а `calculator`, `files` и `web` запускаются по запросу.
- **Wayland**: Нативный запускатель GTK, динамически скомпонованный с `gtk-layer-shell`, для плавающей панели, обработки IME и окна `--settings` без оформления.
- **Интеграция с Core**: Подключается к `remya-core` по сессионной шине D-Bus (`top.remya.Core1`) через пакеты `remya_client` и `remya_ui` для общих тем, шрифтов и атомарного сохранения настроек приложения.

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

- **Структура каталогов**:
  - `lib/main.dart` и `lib/app.dart`: Запуск приложения, разбор флагов CLI и сборка корневого виджета.
  - `lib/features/`: Интерфейс, состояние и контроллеры Flutter по функциям (`launcher`, `apps`, `windows`, `files`, `web`, `clipboard`, `calculator`, `emoji`, `preview`).
  - `lib/src/rust/`: Модульные крейты Rust (`core`, `apps`, `clipboard`, `calculator`, `files`, `web`).
  - `linux/`: Нативный запускатель GTK / `gtk-layer-shell` и метаданные упаковки для рабочего стола.
  - `packaging/aur/`: Рецепты упаковки AUR для Arch Linux.
  - `showcase/`: Генератор адаптивных SVG для README; см. [showcase/README.md](../showcase/README.md).
  - `tool/install.py`: Вспомогательный сценарий установки в каталоги XDG и пользовательской службы systemd.

### Требования и подготовка

- FVM с SDK Flutter, зафиксированным в [`.fvmrc`](../.fvmrc)
- Набор инструментов Rust (редакция `2024`) под управлением `rustup`
- На время разработки соседний checkout `../remya-core`, который даёт `packages/remya_client`, `packages/remya_ui` и `packages/remya_file_icons` (собранным выпускам соседний исходный checkout не нужен)
- Установленный и включённый во время работы **Remya Core** (предоставляет `dbus-1/services/top.remya.Core1.service` и `top.remya.core.service`)
- Зависимости времени выполнения и нативной сборки в Arch Linux:

| Зависимость                                                                           | Назначение                                                                |
|:------------------------------------------------------------------------------------- |:------------------------------------------------------------------------- |
| `gtk3`, `gtk-layer-shell`, `wayland`, `libxkbcommon`, `fontconfig`                    | Наложение layer-shell Wayland, запускатель GTK, ввод и поиск шрифтов     |
| `ripgrep`                                                                             | Поиск по содержимому файлов в области «Файлы»                             |
| `wl-clipboard`                                                                        | Копирование в буфер обмена Wayland для действий с файлами и текстом       |
| `clang`, `cmake`, `ninja`, `python`                                                   | Сборка нативного запускателя Linux и средства установки                   |
| `inter-font`, `ttf-jetbrains-mono`, `noto-fonts-emoji`, `noto-fonts-cjk` *(необязательно)* | Шрифты по умолчанию: интерфейс, моноширинный, эмодзи и CJK            |

```bash
fvm install
fvm flutter pub get --enforce-lockfile
```

### Проверка и локальная установка

```bash
# Форматирование Dart, статический анализ и тесты
fvm dart format --output=none --set-exit-if-changed lib test
fvm flutter analyze
fvm flutter test
python -m unittest tool.test_install

# Форматирование Rust, линты и тесты
cargo fmt --all -- --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked --workspace

# Отладочная сборка Linux (сборки debug и release выполняйте по очереди)
fvm flutter build linux --debug

# Сборка release и установка в локальные каталоги XDG
fvm flutter build linux --release
python tool/install.py
```

## 📜 Лицензия

Проект выпущен по [PolyForm Noncommercial License 1.0.0](../LICENSE). Уведомления о сторонних компонентах лежат в `assets/licenses/`.
