#!/bin/bash
# Build a native, ad-hoc signed macOS bundle with Apple's existing tools.
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-$PWD/build}"
app="$out/LensCue.app"
mkdir -p build/cache "$out"
temp=$(mktemp -d "$PWD/build/compile.XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
bundle="$temp/LensCue.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" "$temp/LensCue.iconset"
flags=(-swift-version 5 -module-cache-path "$PWD/build/cache")
plutil -lint Info.plist
cp Info.plist "$bundle/Contents/"
minimum=$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' Info.plist)
swiftc "${flags[@]}" Icon.swift -o "$temp/MakeIcon"
"$temp/MakeIcon" "$temp/LensCue.iconset"
iconutil -c icns "$temp/LensCue.iconset" -o "$bundle/Contents/Resources/LensCue.icns"
swiftc -O -whole-module-optimization "${flags[@]}" -target "$(uname -m)-apple-macosx$minimum" \
    src/*.swift -o "$bundle/Contents/MacOS/LensCue"
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict "$bundle"
if [[ -e "$app" || -L "$app" ]]; then
    # Repeated identical builds are safe. Never merge into a stale bundle.
    if [[ -d "$app" && ! -L "$app" && -x "$app/Contents/MacOS/LensCue" ]] && diff -qr "$bundle" "$app" >/dev/null; then
        echo "Up to date: $app"
        exit 0
    fi
    echo "Output exists at $app. Choose a new output directory with ./build.sh DIRECTORY." >&2
    exit 1
fi
mv "$bundle" "$app"
echo "Built $app"
