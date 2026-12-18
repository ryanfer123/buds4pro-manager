#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/BudsPanel.iconset Docs
swift -module-cache-path "$PWD/.build/cache" Tools/Artwork.swift
iconutil -c icns "$PWD/.build/BudsPanel.iconset" -o "$PWD/Sources/Resources/BudsPanel.icns"
cp .build/BudsPanel.iconset/icon_256x256.png Docs/Icon.png
