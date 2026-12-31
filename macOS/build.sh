#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:-dist}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd)"
stage="$(mktemp -d "${TMPDIR:-/tmp}/framepick.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/root/Framepick.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$stage/Framepick.iconset"
cp -X macOS/Info.plist "$app/Contents/"
cp -X burst.webp LICENSE "$app/Contents/Resources/"
cp -RX macOS/Framepick.lrplugin "$app/Contents/Resources/"
for n in 16 32 128 256 512; do
    sips -z "$n" "$n" icon-512.png --out "$stage/Framepick.iconset/icon_${n}x${n}.png" >/dev/null
    size=$((2*n))
    sips -z "$size" "$size" icon-512.png --out "$stage/Framepick.iconset/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$stage/Framepick.iconset" -o "$app/Contents/Resources/Framepick.icns"
for arch in arm64 x86_64; do
    xcrun swiftc -O -swift-version 5 -target "$arch-apple-macosx13.0" -module-name Framepick \
      macOS/Review.swift macOS/Shoot.swift macOS/PhotoLibrary.swift macOS/Handoff.swift macOS/Frames.swift macOS/Workspace.swift macOS/main.swift -o "$stage/$arch"
done
exe="$app/Contents/MacOS/Framepick"
lipo -create "$stage/arm64" "$stage/x86_64" -output "$exe"
arches="$(lipo -archs "$exe")"
for arch in arm64 x86_64; do
    [[ " $arches " == *" $arch "* ]] || { echo "Missing $arch"; exit 1; }
done
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict "$app"
ln -s /Applications "$stage/root/Applications"
hdiutil create -quiet -fs HFS+ -format UDZO -volname Framepick -srcfolder "$stage/root" "$stage/Framepick-macOS.dmg"
hdiutil verify -quiet "$stage/Framepick-macOS.dmg"
ditto --norsrc --noextattr -c -k --keepParent "$app" "$stage/Framepick-macOS.zip"
mv "$stage/Framepick-macOS.dmg" "$stage/Framepick-macOS.zip" "$dest/"
cd "$dest"
shasum -a 256 Framepick-macOS.dmg Framepick-macOS.zip > SHA256SUMS.txt
cat SHA256SUMS.txt
