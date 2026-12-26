#!/bin/bash
# Always package a fresh build, then verify the extracted app before publishing locally.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build dist
stage=$(mktemp -d "$PWD/build/package.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
./build.sh "$stage"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
file="LensCue-$version-macOS-$(uname -m).zip"
ditto -c -k --norsrc --noextattr --noacl --noqtn --keepParent "$stage/LensCue.app" "$stage/$file"
unzip -tq "$stage/$file"
ditto -x -k "$stage/$file" "$stage/check"
app="$stage/check/LensCue.app"
test -x "$app/Contents/MacOS/LensCue"
plutil -lint "$app/Contents/Info.plist"
codesign --verify --strict --deep --verbose "$app"
diff -qr "$stage/LensCue.app" "$app"
mv "$stage/$file" dist/
cd dist
shasum -a 256 "$file" > "$file.sha256"
shasum -a 256 -c "$file.sha256"
echo "Verified dist/$file"
