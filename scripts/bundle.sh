#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release

APP="dist/Plae.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Plae "$APP/Contents/MacOS/Plae"
cp scripts/Info.plist "$APP/Contents/Info.plist"
cp assets/Plae.icns "$APP/Contents/Resources/Plae.icns"

# ad-hoc sign เพื่อให้ TCC จำสิทธิ์ Screen Recording ของแอปได้
codesign --force --sign - "$APP"

echo "สร้างเสร็จ: $APP"
echo "เปิดด้วย: open $APP  หรือย้ายไป /Applications"
