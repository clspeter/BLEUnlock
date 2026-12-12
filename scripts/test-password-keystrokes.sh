#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
xcrun swiftc -swift-version 5 BLEUnlock/PasswordKeystrokes.swift Tests/PasswordKeystrokes/main.swift -o build/password-keystrokes-tests
build/password-keystrokes-tests
