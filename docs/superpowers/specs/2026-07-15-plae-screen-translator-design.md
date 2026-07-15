# Plae — แอปแปลภาษาจากหน้าจอสำหรับ macOS

**วันที่:** 2026-07-15
**สถานะ:** อนุมัติ design แล้ว รอทำ implementation plan

## เป้าหมาย

แอปใช้ส่วนตัวบน macOS: กดคีย์ลัด → ลากครอบข้อความบนหน้าจอ → AI อ่านข้อความจากภาพและแปลเป็นไทย → แสดงคำแปลเป็น overlay ใต้บริเวณที่ครอบทันที

## ขอบเขตการใช้งาน (จากการสัมภาษณ์ผู้ใช้)

- เนื้อหาหลัก: UI ของแอป / โค้ด / error message และข้อความจากเอกสาร เว็บ บทความ — แปลทีละส่วนสั้นถึงกลาง ไม่ใช่งาน realtime ถี่ ๆ
- คู่ภาษา: อังกฤษ → ไทย เป็นหลัก + auto-detect ภาษาอื่น (รวมภาษาที่ OCR ยาก เช่น CJK)
- API ที่ผู้ใช้มีอยู่แล้ว: Groq และ OpenRouter

## การตัดสินใจหลัก

| เรื่อง | ตัดสินใจ | เหตุผล |
|---|---|---|
| Pipeline | ส่งภาพให้โมเดล multimodal อ่าน+แปลใน call เดียว (แนวทาง A) | ง่ายสุด แม่นสุด auto-detect ทุกภาษา เห็นบริบทภาพ ยอมแลกกับ latency ~1–2 วิ |
| AI provider | OpenRouter, โมเดลเริ่มต้น `google/gemini-2.5-flash` (เปลี่ยนได้ผ่าน settings) | ผู้ใช้มี key อยู่แล้ว เปลี่ยนโมเดลได้อิสระ Gemini Flash ถูก เร็ว แปลไทยดี |
| เทคโนโลยี | Swift + AppKit เนทีฟ, Swift Package + สคริปต์ bundle เป็น `.app` | UX ดีสุด เบาเครื่อง build ผ่าน CLI ได้โดยไม่ต้องเปิด Xcode |
| รูปแบบแอป | Menu bar app (ไม่มี Dock icon) | เครื่องมือเรียกใช้ด้วยคีย์ลัด ไม่ต้องมีหน้าต่างหลัก |
| ทางเลือกที่ตัดออก | Vision OCR + Groq (แนวทาง B), Hybrid (แนวทาง C) | B: OCR หลายภาษาพลาดง่าย คุณภาพแปลไทยของ Llama ด้อยกว่า / C: ซับซ้อนเกินสำหรับ v1 — ออกแบบ `Translator` เป็น protocol ไว้เผื่อเพิ่มภายหลัง |

## Flow การใช้งาน

1. กดคีย์ลัด global (ค่าเริ่มต้น `⌥⌘T` — เปลี่ยนได้ใน settings)
2. เข้าโหมดเลือกพื้นที่: overlay มืดจางเต็มจอ + cursor crosshair ลากครอบเหมือน `⌘⇧4` (Esc = ยกเลิก)
3. ปล่อยเมาส์ → จับภาพเฉพาะบริเวณที่ครอบด้วย ScreenCaptureKit
4. แสดง panel ใต้บริเวณที่ครอบทันที สถานะ "กำลังแปล…"
5. ส่งภาพ (base64) ไป OpenRouter `chat/completions` พร้อม prompt: อ่านข้อความในภาพ แปลเป็นภาษาปลายทาง (ค่าเริ่มต้นไทย) ตอบเฉพาะคำแปล — เปิด streaming แสดงคำแปลทีละส่วนเพื่อลด perceived latency
6. panel แสดงคำแปล: มีปุ่ม copy, ปิดด้วย Esc หรือคลิกนอก panel
7. ถ้าบริเวณที่ครอบชิดขอบล่างจอจน panel ล้น → แสดงเหนือบริเวณแทน

## องค์ประกอบ

| ส่วน | หน้าที่ | หมายเหตุ |
|---|---|---|
| `HotkeyManager` | ลงทะเบียน/จับ global hotkey | Carbon `RegisterEventHotKey` |
| `RegionSelector` | หน้าต่างโปร่งเต็มจอสำหรับลากครอบ | คืนค่า `CGRect` พิกัดจอ รองรับหลายจอ |
| `ScreenCapturer` | จับภาพตาม rect | ScreenCaptureKit ต้องการสิทธิ์ Screen Recording |
| `Translator` (protocol) | สัญญา: รับภาพ + ภาษาปลายทาง → stream ข้อความคำแปล | จุด extension เดียวสำหรับเพิ่ม provider อื่นภายหลัง |
| `OpenRouterTranslator` | implement `Translator` ผ่าน OpenRouter API | streaming SSE |
| `ResultPanel` | NSPanel ลอยแสดงสถานะ/คำแปล/error | ปุ่ม copy, ปุ่ม retry เมื่อ error |
| `SettingsStore` | เก็บ/อ่านการตั้งค่า | API key ใน Keychain; model, ภาษาปลายทาง, hotkey ใน UserDefaults; แก้ผ่านเมนูจาก menu bar icon |

หลักการ: แต่ละส่วนมีหน้าที่เดียว คุยกันผ่าน interface ชัดเจน ทดสอบแยกส่วนได้

## Error handling

- เน็ตหลุด / API error / timeout → แสดงข้อความ error ใน panel พร้อมปุ่ม retry (ใช้ภาพเดิม ไม่ต้องครอบใหม่)
- ภาพไม่มีข้อความ → prompt สั่งให้โมเดลตอบ marker พิเศษ (เช่น `NO_TEXT`) → แสดง "ไม่พบข้อความในภาพ"
- ยังไม่ได้สิทธิ์ Screen Recording → แจ้งเตือน + เปิดหน้า System Settings ให้
- API key ยังไม่ถูกตั้ง → เปิดหน้าตั้งค่าให้กรอกก่อนใช้งาน

## การทดสอบ

- Unit test: การสร้าง request body, การ parse SSE stream, logic จัดตำแหน่ง panel (ใต้/เหนือบริเวณ), SettingsStore
- Manual test: flow ครอบ-แปล-แสดงผลจริง, สิทธิ์ Screen Recording, หลายจอ — เพราะผูกกับ GUI และ permission ของระบบ

## สิ่งที่ตั้งใจไม่ทำใน v1 (YAGNI)

- โหมดเร็ว Vision OCR + Groq (ค่อยเพิ่มผ่าน `Translator` protocol)
- ประวัติคำแปล, การ pin panel ค้างไว้
- แปลอัตโนมัติต่อเนื่อง (watch mode)
- การ sign/notarize สำหรับแจกจ่าย — ใช้ส่วนตัวในเครื่องเท่านั้น
