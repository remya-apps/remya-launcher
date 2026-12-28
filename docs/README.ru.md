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
inputs.remya-launcher.url = "tarball+https://github.com/remya-apps/remya-launcher/releases/download/v0.4.0/remya-launcher-0.4.0-nix-x86_64.tar.gz";
```

Добавьте `inputs.remya-launcher.nixosModules.default` в список `modules` системы и пересоберите её. Модуль устанавливает Launcher вместе с соответствующим Remya Core `0.6.0`.

### 1c. Ручная установка из архива выпуска (Arch Linux x86_64)

Сначала установите [Remya Core 0.6.0](https://github.com/remya-apps/remya-core/releases/tag/v0.6.0) или новее и перечисленные ниже зависимости времени выполнения. Скачайте архив выпуска для Linux x86_64 и `SHA256SUMS` со страницы [Releases](https://github.com/remya-apps/remya-launcher/releases/tag/v0.4.0). Проверьте архив и запустите входящий в него `tool/install.py`.

```bash
# Зависимости времени выполнения
sudo pacman -S --needed gtk3 gtk-layer-shell fontconfig ripgrep wl-clipboard xdg-utils wayland libxkbcommon

# Проверить контрольную сумму файла
sha256sum -c SHA256SUMS --ignore-missing

# Распаковать и установить
tar --zstd -xf remya_launcher-0.4.0-linux-x86_64.tar.zst
cd remya_launcher-0.4.0-linux-x86_64
python tool/install.py
```

### 2. Настройка Hyprland

В сборках со страницей настроек **Сочетания клавиш** откройте её командой `remya_launcher --settings shortcuts`, чтобы назначить глобальные клавиши для Launcher, буфера обмена и символов.

Для ручной настройки добавьте эти привязки в конфигурацию Hyprland на Lua (например, `~/.config/hypr/hyprland.lua`) и поправьте путь к исполняемому файлу под свою установку. Отпускание любой клавиши Super переключает Launcher, а `Super+V` открывает историю буфера обмена.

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

По умолчанию `Ctrl+F` и `Ctrl+Shift+F` переключают режимы калькулятора вперёд и назад, включая автоматическое определение.

## ✨ Возможности

<p align="center">
  <img src="../showcase/images/launcher-all.svg" alt="Единый поиск Remy'a Launcher" width="840">
</p>

- **Единый поиск по релевантности**: Выстраивает в одном списке установленные приложения, открытые окна Hyprland, локальные файлы, а также историю и закладки браузера; глифы разной формы отличают каждый вид результата.
- **Приложения и окна**: Запускает приложения рабочего стола с их действиями, переключается между открытыми окнами Hyprland, держит частые приложения закреплёнными и учится на привычках использования и близости к запросу.
- **Material Design 3 Expressive**: Формы, типографика, подсказки клавиш и светлая/тёмная схемы, общие для всего набора Remya через Remya Core. Интерфейс следует языковой настройке Remya и поддерживает 20 локалей.
- **Модульные серверы на Rust**: Постоянные службы держат индексацию приложений и захват буфера обмена Wayland мгновенными, а сопроводительные процессы файлов, веба и калькулятора запускаются по запросу.

### Области поиска и действия

<p align="center">
  <img src="../showcase/images/launcher-files.svg" alt="Область файлов со встроенным предпросмотром" width="930">
</p>

**Файлы**: Поиск по имени, пути или содержимому с параллельным обходом каталогов, значками Material Icon Theme и встроенным предпросмотром файлов и папок, включая изображения SVG и растровые изображения.

<p align="center">
  <img src="../showcase/images/launcher-calculator.svg" alt="Область калькулятора, которая читает один ввод как дату или как выражение" width="840">
</p>

**Калькулятор**: математика, единицы, химические величины, валюта, арифметика дат, часовые пояса и системы счисления. Launcher определяет тип вычисления автоматически и поддерживает закреплённые типы и воспроизводимую историю.

<p align="center">
  <img src="../showcase/images/launcher-web.svg" alt="Веб-область с историей браузера и поиском" width="840">
</p>

**Веб**: Объединённые закладки и история подключённых профилей Firefox и браузеров на базе Chromium, упорядоченные по частоте и свежести, плюс прямой адрес и веб-поиск.

<p align="center">
  <img src="../showcase/images/launcher-characters.svg" alt="Область символов с эмодзи и символами Unicode" width="840">
</p>

**Символы**: Многоязычный поиск эмодзи на семи языках рядом с символами Unicode для математики, стрелок, валют и типографики, с вариантами эмодзи.

<p align="center">
  <img src="../showcase/images/launcher-actions.svg" alt="Меню контекстных действий результата" width="930">
</p>

**Контекстные действия**: Фильтруемые меню действий, чтобы открыть, показать, скопировать путь, запустить в терминале, закрепить или переместить в корзину.

### История буфера обмена

<p align="center">
  <img src="../showcase/images/launcher-clipboard.svg" alt="История буфера обмена с фильтрами категорий и предпросмотром" width="1010">
</p>

- **Разные типы и предпросмотр**: Захватывает и показывает текст, код, команды оболочки, изображения, ссылки, списки файлов и цвета, с фильтрами категорий и закреплёнными записями.
- **Хранение с учётом приватности**: Локальная база SQLite; записи, которые менеджеры паролей помечают как конфиденциальные, ненадолго остаются только в памяти и никогда не записываются на диск.

### Настройки

<p align="center">
  <img src="../showcase/images/settings-clipboard.svg" alt="Настройки Remy'a Launcher, страница буфера обмена" width="792">
</p>

Настройки Launcher охватывают хранение буфера обмена, режим запуска, видимость приложений, профили браузера, поиск и предпросмотр файлов, параметры эмодзи и общую тему Material. Remya Core сохраняет эти предпочтения, и изменения применяются сразу.

### Сочетания клавиш

<p align="center">
  <img src="../showcase/images/settings-shortcuts.svg" alt="Настройки Launcher с глобальными привязками Hyprland и поиском сочетаний клавиш в приложении" width="792">
</p>

- **Глобальные сочетания клавиш** могут переключать Launcher или сразу открывать буфер обмена либо символы. Запись предупреждает, если другое действие Hyprland уже использует те же клавиши.
- **Сочетания клавиш в приложении** можно искать по действию или комбинации клавиш. Привязки могут различаться между областями поиска, а значения по умолчанию можно восстановить по одному или все сразу.

## ⚡ Производительность

**v0.4.0**: При быстром запуске Launcher открывается за 182 ms и в простое держит 144 MiB при 0.1% одного ядра CPU, либо за 527 ms по запросу (медиана 10 открытий на 3 дисплеях, Intel Core Ultra 7 255H).

## ⌨️ Разработка

Стек, подготовка и проверки описаны в документации:

- [Разработка](https://apps.remya.top/ru/docs/launcher/development): стек, структура репозитория и проверки
- [Конфигурация и внутреннее устройство](https://apps.remya.top/ru/docs/launcher/internals): службы, ранжирование и зависимости
- [Командная строка](https://apps.remya.top/ru/docs/launcher/cli): флаги и точки входа
- [Замер](https://apps.remya.top/ru/docs/launcher/benchmark): запуск, память и CPU

## 📜 Лицензия

Проект выпущен по [PolyForm Noncommercial License 1.0.0](../LICENSE). Уведомления о сторонних компонентах лежат в `assets/licenses/`.
