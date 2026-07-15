import AppKit

/// หน้าต่าง overlay เต็มจอ (ทุกจอ) สำหรับลากครอบพื้นที่ — Esc ยกเลิก
@MainActor
public final class RegionSelector {
    private var windows: [SelectionWindow] = []
    private var completion: ((CGRect?) -> Void)?

    public init() {}

    public func begin(completion: @escaping (CGRect?) -> Void) {
        self.completion = completion
        windows = NSScreen.screens.map { screen in
            let window = SelectionWindow(screen: screen) { [weak self] rect in
                self?.finish(with: rect)
            }
            window.makeKeyAndOrderFront(nil)
            return window
        }
        NSApp.activate(ignoringOtherApps: true)
        NSCursor.crosshair.set()
    }

    private func finish(with rect: CGRect?) {
        guard let completion else { return }
        self.completion = nil
        windows.forEach { $0.orderOut(nil) }
        windows = []
        NSCursor.arrow.set()
        // กันกรณีลากเล็กเกินไป (คลิกเฉย ๆ) ให้ถือว่ายกเลิก
        if let rect, rect.width >= 5, rect.height >= 5 {
            completion(rect)
        } else {
            completion(nil)
        }
    }
}

private final class SelectionWindow: NSWindow {
    init(screen: NSScreen, onFinish: @escaping (CGRect?) -> Void) {
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        contentView = SelectionView(onFinish: onFinish)
        // ให้ view รับ keyDown (Esc) ได้ทันที
        makeFirstResponder(contentView)
    }

    override var canBecomeKey: Bool { true }
}

private final class SelectionView: NSView {
    private let onFinish: (CGRect?) -> Void
    private var startPoint: CGPoint?   // พิกัดใน view
    private var currentRect: CGRect = .zero

    init(onFinish: @escaping (CGRect?) -> Void) {
        self.onFinish = onFinish
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("ไม่รองรับ init จาก coder") }

    override var acceptsFirstResponder: Bool { true }

    // ให้คลิกแรกบนหน้าต่างที่ยังไม่เป็น key (จออื่นใน multi-monitor) ถึง mouseDown ทันที
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.25).setFill()
        bounds.fill()
        guard currentRect.width > 0 else { return }
        // เจาะรูบริเวณที่เลือกให้เห็นเนื้อหาจริง + ตีกรอบขาว
        currentRect.fill(using: .clear)
        NSColor.white.setStroke()
        let path = NSBezierPath(rect: currentRect)
        path.lineWidth = 1.5
        path.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        startPoint = convert(event.locationInWindow, from: nil)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let startPoint else { return }
        let point = convert(event.locationInWindow, from: nil)
        currentRect = CGRect(
            x: min(startPoint.x, point.x), y: min(startPoint.y, point.y),
            width: abs(point.x - startPoint.x), height: abs(point.y - startPoint.y))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard startPoint != nil, let window else { return }
        // แปลง rect ใน view → พิกัด global ของจอ
        let rectInWindow = convert(currentRect, to: nil)
        let globalRect = window.convertToScreen(rectInWindow)
        onFinish(globalRect)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            onFinish(nil)
        }
    }
}
