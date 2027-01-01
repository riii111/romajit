#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

app="$PWD/.build/TypingTest.app"
mkdir -p "$app/Contents/MacOS"
cp Tests/InstalledIME/Info.plist "$app/Contents/"
swiftc Tests/InstalledIME/main.swift -o "$app/Contents/MacOS/TypingTest"
codesign --force -s - "$app"
exec "$app/Contents/MacOS/TypingTest"
