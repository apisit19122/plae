#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# build .app ให้สดใหม่ก่อนเสมอ
./scripts/bundle.sh

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" scripts/Info.plist)
STAGING="dist/dmg-staging"
DMG="dist/Plae-${VERSION}.dmg"

rm -rf "$STAGING" "$DMG"
mkdir -p "$STAGING"
cp -R dist/Plae.app "$STAGING/"
ln -s /Applications "$STAGING/Applications"

cat > "$STAGING/วิธีติดตั้ง.txt" <<'EOF'
วิธีติดตั้ง Plae — แอปแปลภาษาจากหน้าจอ (macOS 14 ขึ้นไป)

1. ลาก Plae ไปที่โฟลเดอร์ Applications (ไอคอนข้าง ๆ กันนี้เลย)

2. เปิดครั้งแรก: คลิกขวาที่ Plae ใน Applications → Open → กด Open ยืนยัน
   (แอปนี้เป็นแอปแจกฟรี ไม่ได้ notarize กับ Apple — macOS จึงเตือนเฉพาะครั้งแรก)

   ถ้าเปิดไม่ได้และขึ้นว่าไฟล์เสียหาย ("damaged") ให้เปิด Terminal แล้วรัน:
   xattr -d com.apple.quarantine /Applications/Plae.app
   แล้วเปิดแอปใหม่อีกครั้ง

3. แอปจะขอสิทธิ์ Screen Recording (บันทึกหน้าจอ) — เปิดสิทธิ์ให้ใน
   System Settings → Privacy & Security แล้วเปิดแอปใหม่หนึ่งครั้ง

4. คลิกไอคอนแอปบน menu bar (มุมขวาบนของจอ) → ตั้งค่า… →
   ใส่ OpenRouter API key ของคุณเอง
   (สร้าง key ได้ที่ https://openrouter.ai — ต้องเติมเครดิตเล็กน้อย
   โมเดลเริ่มต้น google/gemini-2.5-flash ค่าใช้จ่ายต่อครั้งต่ำมาก)

5. เริ่มใช้งาน: กด ⌥⌘T แล้วลากครอบข้อความบนหน้าจอ →
   คำแปลภาษาไทยจะแสดงใต้บริเวณที่ครอบทันที

ปุ่มที่ใช้:
  ⌥⌘T          เริ่มครอบพื้นที่เพื่อแปล
  Esc           ยกเลิกการครอบ / ปิดหน้าต่างคำแปล
  คลิกที่อื่น     ปิดหน้าต่างคำแปล

เปลี่ยนโมเดล / ภาษาปลายทาง / คีย์ลัด ได้จากเมนู ตั้งค่า…
EOF

hdiutil create -volname "Plae" -srcfolder "$STAGING" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGING"

echo "สร้างเสร็จ: $DMG"
echo "ส่งไฟล์นี้ให้คนอื่นได้เลย — ในดิสก์อิมเมจมีวิธีติดตั้งแนบไว้แล้ว"
