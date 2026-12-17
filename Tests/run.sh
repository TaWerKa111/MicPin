#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/module-cache
swiftc -swift-version 6 -D PIN_TESTS -module-cache-path "$PWD/build/module-cache" \
    Sources/main.swift Tests/PinningTests.swift -o build/PinningTests
build/PinningTests
