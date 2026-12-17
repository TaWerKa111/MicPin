# MicPin

[![Release](https://img.shields.io/github/v/release/TaWerKa111/MicPin?style=flat-square)](https://github.com/TaWerKa111/MicPin/releases/latest)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-black?style=flat-square&logo=apple)](https://github.com/TaWerKa111/MicPin)
[![Swift](https://img.shields.io/badge/Swift-CoreAudio-F05138?style=flat-square&logo=swift&logoColor=white)](https://github.com/TaWerKa111/MicPin)
[![License: MIT](https://img.shields.io/badge/License-MIT-green?style=flat-square)](./LICENSE)

**Keep your preferred macOS input microphone pinned when AirPods connect** — listen through AirPods in full stereo quality without macOS switching your input to Bluetooth HFP.

[Русская версия ↓](#русская-версия)

![MicPin demo](./assets/demo.gif)

## Why

Whenever AirPods connect to macOS, the system automatically switches the default audio input to the AirPods microphone, dropping Bluetooth playback into low-bitrate HFP ("telephone") mode and bypassing your desk or MacBook mic.

**MicPin** sits quietly in the macOS menu bar, listens to CoreAudio device events, and immediately restores your pinned input microphone — while keeping AirPods as your audio output.

- **Zero audio recording** — never accesses or captures microphone audio
- **Zero polling** — purely event-driven via CoreAudio property listeners
- **Lightweight native Swift** — no Electron, no background bloat, launch-at-login option

## Install

On Apple Silicon Macs (macOS 13+):

```sh
installer="$(mktemp -t micpin-install)"
curl -fL https://raw.githubusercontent.com/TaWerKa111/MicPin/main/install.sh -o "$installer" && bash "$installer"
rm -f "$installer"
```

The installer downloads the latest [GitHub Release](https://github.com/TaWerKa111/MicPin/releases/latest), verifies its SHA-256 checksum and code signature, installs `MicPin.app` into `~/Applications`, and launches it (pass `--no-launch` to skip launching).

Or download the ZIP directly from [Releases](https://github.com/TaWerKa111/MicPin/releases/latest) and drag `MicPin.app` into Applications.

### Build from source (Apple Silicon or Intel)

```sh
git clone https://github.com/TaWerKa111/MicPin.git
cd MicPin
./build.sh
open "build/MicPin-macOS-$(uname -m).zip"
```

## Usage

1. Click the **microphone icon** in the macOS menu bar.
2. Select the input you want to pin (e.g., your USB/XLR mic or **Built-in Microphone (auto)**).
3. Keep AirPods selected as your **Output** device — macOS will no longer hijack your input when AirPods connect.
4. Enable **Launch at Login** from the same menu if you want MicPin running automatically.

*Note: MicPin manages the macOS system default input. If a calling app (Zoom, Meet, Discord, etc.) explicitly hardcodes AirPods inside its own settings, set it to "System Default" or your preferred mic.*

Inspired by [NoMicSwitch](https://github.com/marks-zyz/NoMicSwitch).

---

## Русская версия

MicPin закрепляет системный микрофон macOS. Когда подключаются AirPods и macOS переключает аудиовход, приложение возвращает выбранный микрофон. Звук по-прежнему можно слушать через AirPods.

## Установка

На Mac с Apple Silicon и macOS 13 или новее открой «Терминал» и выполни:

```sh
installer="$(mktemp -t micpin-install)"
curl -fL https://raw.githubusercontent.com/TaWerKa111/MicPin/main/install.sh -o "$installer" && bash "$installer"
rm -f "$installer"
```

Скрипт скачает сборку из [релиза](https://github.com/TaWerKa111/MicPin/releases/latest), проверит контрольную сумму и подпись пакета, установит приложение в личную папку `~/Applications` и запустит его. Параметр `--no-launch` устанавливает приложение без запуска.

Можно также скачать ZIP из релиза, распаковать и перенести `MicPin.app` в «Программы».

### Сборка на Intel Mac или из исходников

Установи Xcode Command Line Tools командой `xcode-select --install`, затем выполни:

```sh
git clone https://github.com/TaWerKa111/MicPin.git
cd MicPin
./build.sh
open "build/MicPin-macOS-$(uname -m).zip"
```

Перенеси распакованный `MicPin.app` в «Программы» и открой его.

## Как выбрать микрофон

1. Подключи нужный микрофон и нажми **значок микрофона в верхней строке меню macOS**.
2. Нажми на название нужного входа, например **fifine Microphone**. Для микрофона MacBook выбери **Встроенный микрофон (авто)**.
3. Если фиксация на паузе, нажми **Возобновить фиксацию**. В верхней строчке меню появится **«Закреплён: …»** с названием микрофона.

Если входа нет в списке, проверь, видит ли его macOS в **Системные настройки → Звук → Вход**, затем открой меню MicPin снова. Чтобы AirPods продолжали играть звук, выбери их в разделе **Звук → Выход**.

Чтобы MicPin открывался после входа в macOS, включи **Запускать при входе** в том же меню.

## Как это работает

MicPin подписывается на события CoreAudio о смене системного входа и подключении устройств. Если выбранный микрофон отключён, macOS может использовать доступный вход. При повторном подключении MicPin вернёт выбранный микрофон. Приложение управляет только системным входом. Если внутри приложения для звонков явно выбраны AirPods, укажи там системный вход или нужный микрофон.

MicPin не записывает звук и не меняет громкость или устройство вывода. Идея реактивного переключения вдохновлена [NoMicSwitch](https://github.com/marks-zyz/NoMicSwitch).
