#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:?Pass a fresh output directory}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd)"
app="$dest/Recorder.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp burst.webp "$app/Resources/"
cp -RX macOS/Framepick.lrplugin "$app/Resources/"
cp macOS/Info.plist "$app/"
xcrun swiftc -O -swift-version 5 -D RECORD macOS/Review.swift macOS/Shoot.swift macOS/PhotoLibrary.swift macOS/Handoff.swift macOS/Frames.swift macOS/Workspace.swift macOS/Record.swift macOS/main.swift -o "$app/MacOS/Framepick"
"$app/MacOS/Framepick" "$dest" -AppleLanguages '(en)'
