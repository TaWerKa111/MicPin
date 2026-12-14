#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p build/MicPin.app/Contents/MacOS build/module-cache
app="$PWD/build/MicPin.app"
for arch in arm64 x86_64; do
    xcrun swiftc -swift-version 6 -O -target "$arch-apple-macosx13.0" \
        -module-cache-path "$PWD/build/module-cache" \
        Sources/main.swift -o "build/MicPin-$arch"
done
xcrun lipo -create build/MicPin-arm64 build/MicPin-x86_64 -output "$app/Contents/MacOS/MicPin"
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
printf '%s\n' "$app"
