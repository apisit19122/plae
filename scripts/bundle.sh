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

# sign ด้วย self-signed certificate ของเครื่องนี้ — ตัวตนของแอปคงที่ทุก build
# TCC จึงจำสิทธิ์ Screen Recording ได้ (ad-hoc sign ผูกกับ hash ของ binary สิทธิ์หลุดทุกครั้งที่ build)
IDENTITY="Plae Local Signing"
if [[ "$(security find-identity -p codesigning)" != *"\"$IDENTITY\""* ]]; then
    echo "สร้าง certificate \"$IDENTITY\" ใน login keychain (ทำครั้งเดียวต่อเครื่อง)"
    TMP="$(mktemp -d)"
    trap 'rm -rf "$TMP"' EXIT
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=$IDENTITY" \
        -addext "keyUsage=critical,digitalSignature" \
        -addext "extendedKeyUsage=critical,codeSigning" \
        -keyout "$TMP/key.pem" -out "$TMP/cert.pem"
    /usr/bin/openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
        -name "$IDENTITY" -passout pass:plae -out "$TMP/identity.p12"
    security import "$TMP/identity.p12" -k "$HOME/Library/Keychains/login.keychain-db" \
        -P plae -T /usr/bin/codesign
fi
codesign --force --sign "$IDENTITY" "$APP"

echo "สร้างเสร็จ: $APP"
echo "เปิดด้วย: open $APP  หรือย้ายไป /Applications"
