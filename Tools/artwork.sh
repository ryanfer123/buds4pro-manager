#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/MyBuds.iconset Docs
swift -module-cache-path "$PWD/.build/cache" Tools/Artwork.swift
iconutil -c icns "$PWD/.build/MyBuds.iconset" -o "$PWD/Sources/Resources/MyBuds.icns"
cp .build/MyBuds.iconset/icon_256x256.png Docs/MyBuds-Icon.png
