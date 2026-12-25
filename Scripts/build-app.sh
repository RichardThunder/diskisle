#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
flags=(-c release --arch arm64 --arch x86_64)
swift build "${flags[@]}" --product DiskIsle
binary="$(swift build "${flags[@]}" --show-bin-path)/DiskIsle"
archs="$(lipo -archs "$binary")"
[[ "$archs" == *arm64* && "$archs" == *x86_64* ]] || { echo "Missing architecture in $archs" >&2; exit 1; }
mkdir -p dist .build
stage="$(mktemp -d .build/package.XXXXXX)"
trap 'rm -rf "$stage"' EXIT
app="$stage/DiskIsle.app"
mkdir -p "$app/Contents/"{MacOS,Resources} "$stage/AppIcon.iconset"
cp "$binary" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/LICENSE"
plutil -lint "$app/Contents/Info.plist"
swift Scripts/Icon.swift "$stage/AppIcon.iconset"
iconutil -c icns "$stage/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict "$app"
ditto "$app" dist/DiskIsle.app
codesign --verify --deep --strict dist/DiskIsle.app
ditto -c -k --keepParent dist/DiskIsle.app dist/DiskIsle-macOS.zip
echo "Built $PWD/dist/DiskIsle.app"
