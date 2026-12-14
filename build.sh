#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p build/module-cache
staging="$(mktemp -d /tmp/micpin-build.XXXXXXXX)"
trap 'rm -rf "$staging"' EXIT
app="$staging/MicPin.app"
mkdir -p "$app/Contents/MacOS"

arch="$(uname -m)"
xcrun swiftc -swift-version 6 -O -target "$arch-apple-macosx13.0" \
    -module-cache-path "$PWD/build/module-cache" \
    Sources/main.swift -o "$app/Contents/MacOS/MicPin"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --keepParent "$app" "build/MicPin-macOS-$arch.zip"
printf '%s\n' "$PWD/build/MicPin-macOS-$arch.zip"
