#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:?Pass a fresh output directory}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd)"
app="$dest/Recorder.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp burst.webp "$app/Resources/"
cp macOS/Info.plist "$app/"
xcrun swiftc -swift-version 5 -D RECORD macOS/Frames.swift macOS/Workspace.swift macOS/Record.swift macOS/main.swift -o "$app/MacOS/Framepick"
"$app/MacOS/Framepick" "$dest" -AppleLanguages '(en)'
