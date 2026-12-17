#!/bin/bash
set -euo pipefail

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

launch=true
case "${1:-}" in
    "") ;;
    --no-launch) launch=false ;;
    *) fail "Использование: bash install.sh [--no-launch]" ;;
esac
[[ $# -le 1 ]] || fail "Использование: bash install.sh [--no-launch]"
[[ "$(uname -s)" == Darwin ]] || fail "SteadyMic работает только на macOS."
[[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 13 ]] || fail "Нужна macOS 13 или новее."
[[ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" == 1 ]] ||
    fail "Для Intel Mac собери SteadyMic из исходников по инструкции в README."

version=v0.1.2
asset=MicPin-macOS-arm64.zip
checksum=06e0ebbd1ecda2ca3ff222dd08393f279f9873942bd20c96facb480609ed8c1e
install_dir="${MICPIN_INSTALL_DIR:-$HOME/Applications}"
if [[ -z "${MICPIN_INSTALL_DIR:-}" && -d /Applications/MicPin.app && ! -e "$install_dir/MicPin.app" ]]; then
    install_dir=/Applications
fi
app="$install_dir/MicPin.app"

temp="$(mktemp -d "${TMPDIR:-/tmp}/micpin-install.XXXXXXXX")"
trap 'rm -rf "$temp"' EXIT
curl --fail --silent --show-error --location --retry 2 \
    "https://github.com/TaWerKa111/MicPin/releases/download/$version/$asset" \
    -o "$temp/$asset"
printf '%s  %s\n' "$checksum" "$temp/$asset" | shasum -a 256 -c -
ditto -x -k "$temp/$asset" "$temp"
source_app="$temp/MicPin.app"
codesign --verify --strict "$source_app"

if [[ -e "$app" || -L "$app" ]]; then
    if [[ -L "$app" ]] || ! codesign --verify --strict "$app" ||
        ! cmp -s "$source_app/Contents/MacOS/MicPin" "$app/Contents/MacOS/MicPin"; then
        fail "В $app уже есть другая сборка. Выйди из SteadyMic, перенеси старую копию в Корзину и повтори установку."
    fi
    printf 'SteadyMic %s уже установлен.\n' "$version"
else
    mkdir -p "$install_dir"
    # Готовим пакет рядом с местом установки, чтобы перенести его одним переименованием.
    pending="$(mktemp -d "$install_dir/.micpin-install.XXXXXXXX")"
    trap 'rm -rf "$temp" "$pending"' EXIT
    ditto --norsrc --noextattr "$source_app" "$pending/MicPin.app"
    codesign --verify --strict "$pending/MicPin.app"
    mv -n "$pending/MicPin.app" "$app"
    [[ ! -e "$pending/MicPin.app" ]] || fail "Во время установки в $app появилась другая копия SteadyMic."
    codesign --verify --strict "$app"
    printf 'SteadyMic установлен в %s\n' "$app"
fi

if "$launch"; then
    open "$app"
    printf 'Нажми значок микрофона в верхней строке меню и выбери нужный вход.\n'
fi
