#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
app=.build/Caffeinate.app
mkdir -p "$app/Contents/"{MacOS,Resources}
cp "$(swift build -c release --show-bin-path)/Caffeinate" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "Built $app"
