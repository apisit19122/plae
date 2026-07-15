import AppKit
import PlaeKit

// main.swift รันบน main thread อยู่แล้วตั้งแต่ process เริ่ม แต่ compiler ยังมองว่าเป็น
// nonisolated context เชิง static — ใช้ assumeIsolated เพื่อยืนยัน isolation โดยไม่เปลี่ยนพฤติกรรม
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
