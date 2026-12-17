#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="build/Desktop To-do Beta.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp -X src/Info.plist "$app/Contents/"
cp -X src/*.{icns,js,html,png,wav,mp3} "$app/Contents/Resources/"
xcrun swiftc -O -target arm64-apple-macosx14.0 "src/Desktop To-do.swift" -o "$app/Contents/MacOS/Desktop To-do"
xattr -cr "$app"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
