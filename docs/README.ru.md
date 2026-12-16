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

Назначение, метод и этот результат: [Замер](https://apps.remya.top/ru/docs/launcher/benchmark).

## ⌨️ Разработка

Стек, подготовка и проверки описаны в документации:

- [Разработка](https://apps.remya.top/ru/docs/launcher/development): стек, структура репозитория и проверки
- [Конфигурация и внутреннее устройство](https://apps.remya.top/ru/docs/launcher/internals): службы, ранжирование и зависимости
- [Командная строка](https://apps.remya.top/ru/docs/launcher/cli): флаги и точки входа
- [Замер](https://apps.remya.top/ru/docs/launcher/benchmark): запуск, память и CPU для v0.3.0

## 📜 Лицензия

Проект выпущен по [PolyForm Noncommercial License 1.0.0](../LICENSE). Уведомления о сторонних компонентах лежат в `assets/licenses/`.
