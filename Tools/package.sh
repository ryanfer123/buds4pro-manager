#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Run after build.sh with dmgbuild installed in the active Python environment.
version=$(plutil -extract CFBundleShortVersionString raw MyBuds.app/Contents/Info.plist)
name="MyBuds-$version-macOS-arm64.dmg"
codesign --verify --strict --deep MyBuds.app
mkdir -p .build/dist
swift -module-cache-path "$PWD/.build/cache" Tools/Installer.swift .build
python3 -m dmgbuild -s Tools/dmg-settings.py "MyBuds $version" ".build/dist/$name"
cd .build/dist
hdiutil verify "$name"
shasum -a 256 "$name" > "$name.sha256"
shasum -a 256 -c "$name.sha256"
