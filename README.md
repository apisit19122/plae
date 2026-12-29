# Plae — แปลภาษาจากหน้าจอ (macOS)

กดคีย์ลัด → ลากครอบข้อความบนหน้าจอ → AI อ่าน+แปลเป็นไทย แสดงผลใต้บริเวณที่ครอบทันที

## ใช้งาน

| ปุ่ม | ทำอะไร |
|---|---|
| `⌥⌘T` (ค่าเริ่มต้น) | เริ่มครอบพื้นที่เพื่อแปล |
| ลากเมาส์ | เลือกบริเวณข้อความ |
| `Esc` | ยกเลิกการครอบ / ปิด panel |
| คลิกนอก panel | ปิด panel |

แปลข้อความที่พิมพ์หรือวางเอง (ไทย → อังกฤษ): icon บน menu bar → แปลข้อความ… แล้วพิมพ์ได้เลย คำแปลขึ้นเองเมื่อหยุดพิมพ์

ตั้งค่า API key (9Router), โมเดล, ภาษาปลายทาง, คีย์ลัด ได้จาก icon บน menu bar → ตั้งค่า…

## ติดตั้ง

```bash
./scripts/bundle.sh
rm -rf /Applications/Plae.app && mv dist/Plae.app /Applications/
open /Applications/Plae.app
```

รอบแรก macOS จะขอสิทธิ์ **Screen Recording** — เปิดให้แล้วเปิดแอปใหม่หนึ่งครั้ง

`bundle.sh` sign แอปด้วย self-signed certificate ชื่อ `Plae Local Signing` ซึ่งสร้างให้เองใน login keychain ตอน build ครั้งแรกของแต่ละเครื่อง (macOS อาจถามรหัสผ่าน keychain ให้กด Always Allow) — build ใหม่กี่รอบสิทธิ์ Screen Recording ก็ไม่หลุด คนในทีมที่จะใช้ให้ clone แล้ว build บนเครื่องตัวเองตามคำสั่งข้างบน

## สร้าง .dmg สำหรับแจกคนอื่น

```bash
./scripts/make-dmg.sh   # ได้ dist/Plae-<เวอร์ชัน>.dmg
```

ใน dmg มี `Plae.app` + ทางลัดไป Applications + `วิธีติดตั้ง.txt` (ภาษาไทย) แนบไว้ครบ

ข้อจำกัด: แอป sign ด้วย **self-signed certificate ไม่ได้ notarize** (ไม่มีบัญชี Apple Developer) — ผู้รับต้องเปิดครั้งแรกด้วย **คลิกขวา → Open** หรือถ้าโดนบล็อกว่า "damaged" ให้รัน:

```bash
xattr -d com.apple.quarantine /Applications/Plae.app
```

ผู้รับต้องรัน 9Router ที่ `127.0.0.1:20128` บนเครื่องตัวเอง และใส่ API key ของ 9Router ในเมนู ตั้งค่า… — รายละเอียดทั้งหมดอยู่ใน `วิธีติดตั้ง.txt` แล้ว

## พัฒนา

```bash
swift build        # build
swift test         # unit tests
swift run          # รันแบบ dev (สิทธิ์ Screen Recording จะถูกขอในนามของ Terminal)
```

โครงสร้าง: logic ทั้งหมดอยู่ใน `Sources/PlaeKit/` (มี unit test ใน `Tests/PlaeTests/`), ส่วน `Sources/Plae/main.swift` เป็นแค่ entry point

Spec และ plan อยู่ที่ `docs/superpowers/`
