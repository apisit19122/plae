# Plae — แปลภาษาจากหน้าจอ (macOS)

กดคีย์ลัด → ลากครอบข้อความบนหน้าจอ → AI อ่าน+แปลเป็นไทย แสดงผลใต้บริเวณที่ครอบทันที

## ใช้งาน

| ปุ่ม | ทำอะไร |
|---|---|
| `⌥⌘T` (ค่าเริ่มต้น) | เริ่มครอบพื้นที่เพื่อแปล |
| ลากเมาส์ | เลือกบริเวณข้อความ |
| `Esc` | ยกเลิกการครอบ / ปิด panel |
| คลิกนอก panel | ปิด panel |

ตั้งค่า API key (OpenRouter), โมเดล, ภาษาปลายทาง, คีย์ลัด ได้จาก icon บน menu bar → ตั้งค่า…

## ติดตั้ง

```bash
./scripts/bundle.sh
rm -rf /Applications/Plae.app && mv dist/Plae.app /Applications/
open /Applications/Plae.app
```

รอบแรก macOS จะขอสิทธิ์ **Screen Recording** — เปิดให้แล้วเปิดแอปใหม่หนึ่งครั้ง

## พัฒนา

```bash
swift build        # build
swift test         # unit tests
swift run          # รันแบบ dev (สิทธิ์ Screen Recording จะถูกขอในนามของ Terminal)
```

โครงสร้าง: logic ทั้งหมดอยู่ใน `Sources/PlaeKit/` (มี unit test ใน `Tests/PlaeTests/`), ส่วน `Sources/Plae/main.swift` เป็นแค่ entry point

Spec และ plan อยู่ที่ `docs/superpowers/`
