#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./Scripts/build-app.sh
stage="$(mktemp -d "$PWD/.build/release.XXXXXX")"
trap 'rm -r "$stage"' EXIT
app=dist/DiskIsle.app
base=DiskIsle-macOS
productbuild --component "$app" /Applications "$stage/$base.pkg"
mkdir "$stage/image"
ditto "$app" "$stage/image/DiskIsle.app"
ln -s /Applications "$stage/image/Applications"
hdiutil create -srcfolder "$stage/image" -volname DiskIsle -fs HFS+ -format UDZO "$stage/$base.dmg"
hdiutil verify "$stage/$base.dmg"
pkgutil --expand-full "$stage/$base.pkg" "$stage/check"
payload="$(find "$stage/check" -name DiskIsle.app -type d -print -quit)"
codesign --verify --deep --strict "$payload"
cmp "$payload/Contents/MacOS/DiskIsle" "$app/Contents/MacOS/DiskIsle"
mv "$stage/$base.pkg" "$stage/$base.dmg" dist/
cd dist
shasum -a 256 "$base.dmg" "$base.pkg" "$base.zip" > SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt
