# SteadyMic

[![Release](https://img.shields.io/github/v/release/TaWerKa111/MicPin?style=flat-square)](https://github.com/TaWerKa111/MicPin/releases/latest)
[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-black?style=flat-square&logo=apple)](https://github.com/TaWerKa111/MicPin)
[![Swift](https://img.shields.io/badge/Swift-CoreAudio-F05138?style=flat-square&logo=swift&logoColor=white)](https://github.com/TaWerKa111/MicPin)
[![License: MIT](https://img.shields.io/badge/License-MIT-green?style=flat-square)](./LICENSE)
[![Discussions](https://img.shields.io/badge/GitHub-Discussions-9cff48?style=flat-square&logo=github&logoColor=black)](https://github.com/TaWerKa111/MicPin/discussions)
[![Support via Tribute](https://img.shields.io/badge/Support-Tribute-22b8ff?style=flat-square&logo=telegram&logoColor=white)](https://web.tribute.tg/d/WNc)

> **Free, native & open-source — install it once and forget Bluetooth mic drops forever!** Feedback and ideas are welcome in [Discussions](https://github.com/TaWerKa111/MicPin/discussions).

**Keep your preferred macOS input microphone pinned when AirPods connect** — listen through AirPods in full stereo quality without macOS switching your input to Bluetooth HFP.

[Русская версия ↓](#русская-версия)

![SteadyMic demo](./assets/demo.gif)

## Why

Whenever AirPods connect to macOS, the system automatically switches the default audio input to the AirPods microphone, dropping Bluetooth playback into low-bitrate HFP ("telephone") mode and bypassing your desk or MacBook mic.

**SteadyMic** sits quietly in the macOS menu bar, listens to CoreAudio device events, and immediately restores your pinned input microphone — while keeping AirPods as your audio output.

- **Zero audio recording** — never accesses or captures microphone audio
- **Zero polling** — purely event-driven via CoreAudio property listeners
- **Lightweight native Swift** — no Electron, no background bloat, launch-at-login option

## Install

On Apple Silicon with macOS 13 or later, install with Homebrew.

```sh
brew install --cask dadg-tech/tap/micpin
```

You can also use the install script.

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

Run `./Tests/run.sh` to test the pinning rules without audio hardware.

## Usage

1. Click the **microphone icon** in the macOS menu bar.
2. Select the input you want to pin (e.g., your USB/XLR mic or **Built-in Microphone (auto)**).
3. Keep AirPods selected as your **Output** device — macOS will no longer hijack your input when AirPods connect.
4. Enable **Launch at Login** from the same menu if you want SteadyMic running automatically.

SteadyMic uses Russian when Russian is the first preferred language in macOS and English otherwise.

- At launch, on selection or resume, and when devices or the default input change, SteadyMic checks the input immediately and again after 0.25, 0.75, and 2 seconds. It verifies each change by reading the default input back.
- If your pinned mic disconnects, SteadyMic uses the built-in mic if available. The missing mic stays checked in the menu and SteadyMic switches back automatically when it reconnects.
- If another app keeps switching inputs, SteadyMic allows up to eight restore attempts in 10 seconds. If another attempt is needed, it pauses for 30 seconds, then resumes automatically. Select an input or click **Resume pinning** to resume sooner.

*Note: SteadyMic manages the macOS system default input. If a calling app (Zoom, Meet, Discord, etc.) explicitly hardcodes AirPods inside its own settings, set it to "System Default" or your preferred mic.*

Inspired by [NoMicSwitch](https://github.com/marks-zyz/NoMicSwitch).

---

## Русская версия

SteadyMic закрепляет системный микрофон macOS. Когда подключаются AirPods и macOS переключает аудиовход, приложение возвращает выбранный микрофон. Звук по-прежнему можно слушать через AirPods.

## Установка

На Mac с Apple Silicon и macOS 13 или новее установи приложение через Homebrew.

```sh
brew install --cask dadg-tech/tap/micpin
```

Можно также воспользоваться скриптом установки.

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

Команда `./Tests/run.sh` проверяет логику фиксации без аудиоустройств.

## Как выбрать микрофон

1. Подключи нужный микрофон и нажми **значок микрофона в верхней строке меню macOS**.
2. Нажми на название нужного входа, например **fifine Microphone**. Для микрофона MacBook выбери **Встроенный микрофон (авто)**.
3. Если фиксация на паузе, нажми **Возобновить фиксацию**. В верхней строчке меню появится **«Закреплён: …»** с названием микрофона.

Если входа нет в списке, проверь, видит ли его macOS в **Системные настройки → Звук → Вход**, затем открой меню SteadyMic снова. Чтобы AirPods продолжали играть звук, выбери их в разделе **Звук → Выход**.

Чтобы SteadyMic открывался после входа в macOS, включи **Запускать при входе** в том же меню.

## Как это работает

Если русский стоит первым в списке предпочитаемых языков macOS, интерфейс SteadyMic будет на русском языке. В остальных случаях — на английском.

- При запуске, выборе микрофона, возобновлении фиксации и получении событий CoreAudio о смене входа или списка устройств SteadyMic проверяет вход сразу и ещё через 0,25, 0,75 и 2 секунды. После каждого переключения SteadyMic проверяет, какой вход выбрала система.
- Если выбранный микрофон отключён, SteadyMic временно закрепит встроенный микрофон, если он доступен. Отключённый микрофон останется отмеченным в меню. При повторном подключении SteadyMic автоматически вернёт его.
- Если другая программа постоянно меняет вход, SteadyMic делает до восьми попыток вернуть микрофон за 10 секунд. Если нужна ещё одна попытка, фиксация приостанавливается на 30 секунд и затем возобновляется автоматически. Чтобы продолжить раньше, выбери микрофон или нажми **Возобновить фиксацию**.

Приложение управляет только системным входом. Если внутри приложения для звонков явно выбраны AirPods, укажи там системный вход или нужный микрофон.

SteadyMic не записывает звук и не меняет громкость или устройство вывода. Идея реактивного переключения вдохновлена [NoMicSwitch](https://github.com/marks-zyz/NoMicSwitch).

---

## More from DADG Labs

- [LocalLLMBar](https://github.com/dadg-tech/LocalLLMBar) — Monitor and unload local LLMs on Apple Silicon
- [handy-ru-mlx](https://github.com/dadg-tech/handy-ru-mlx) — Local Russian dictation on Apple Silicon
- [local-kb](https://github.com/dadg-tech/local-kb) — Local knowledge base for coding agents
- [sync-harnesses](https://github.com/dadg-tech/sync-harnesses) — Sync coding-agent rules and MCP configs
- [Check-in MCP](https://github.com/dadg-tech/checkin-mcp) — Read-only MCP access to your Check-in garage
- [Корзина](https://github.com/dadg-tech/vkusvill-codex-marketplace) — Grocery lists and shopping comparisons in Codex

[All DADG Labs projects](https://dadg-tech.github.io)

## Support

**MicPin (SteadyMic)** is free and open-source — please use it, share it with anyone tired of AirPods stealing their mic, and star the repo if it helps.

If it saved your calls and studio audio, you can buy me a coffee via **[Tribute](https://web.tribute.tg/d/WNc)** ([open in Telegram](https://t.me/tribute/app?startapp=dWNc)) ☕
