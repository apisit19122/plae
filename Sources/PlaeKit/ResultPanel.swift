import AppKit

/// Panel ลอยแสดงคำแปลใต้ (หรือเหนือ) บริเวณที่ครอบ
public final class ResultPanel: NSPanel {
    public var onRetry: (() -> Void)?
    public var onClose: (() -> Void)?

    private let textLabel = NSTextField(wrappingLabelWithString: "")
    private let copyButton = NSButton(title: "คัดลอก", target: nil, action: #selector(copyTranslation))
    private let retryButton = NSButton(title: "ลองใหม่", target: nil, action: #selector(retry))
    private var selectionRect: CGRect = .zero
    private var translationText = ""
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private let panelWidth: CGFloat = 360

    public init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 100),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        // AppDelegate ยังถือ reference อยู่หลัง close — ห้ามให้ AppKit release เอง
        isReleasedWhenClosed = false

        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 10
        contentView = effect

        textLabel.font = .systemFont(ofSize: 14)
        textLabel.isSelectable = true
        effect.addSubview(textLabel)

        for button in [copyButton, retryButton] {
            button.target = self
            button.bezelStyle = .rounded
            button.controlSize = .small
            effect.addSubview(button)
        }
    }

    public override var canBecomeKey: Bool { true }

    // MARK: - สถานะ

    public func show(for selection: CGRect) {
        selectionRect = selection
        translationText = ""
        textLabel.stringValue = "กำลังแปล…"
        copyButton.isEnabled = false
        retryButton.isHidden = true
        relayout()
        makeKeyAndOrderFront(nil)
        installClickMonitors()
    }

    public func setText(_ text: String) {
        translationText = text
        textLabel.stringValue = text
        copyButton.isEnabled = true
        retryButton.isHidden = true
        relayout()
    }

    public func showInfo(_ message: String) {
        translationText = ""
        textLabel.stringValue = message
        copyButton.isEnabled = false
        retryButton.isHidden = true
        relayout()
    }

    public func showError(_ message: String, canRetry: Bool = true) {
        translationText = ""
        textLabel.stringValue = "เกิดข้อผิดพลาด: \(message)"
        copyButton.isEnabled = false
        retryButton.isHidden = !canRetry
        relayout()
    }

    // MARK: - Layout

    private func relayout() {
        let padding: CGFloat = 14
        let buttonRowHeight: CGFloat = 26
        let textWidth = panelWidth - padding * 2
        let bounding = (textLabel.stringValue as NSString).boundingRect(
            with: NSSize(width: textWidth, height: 480),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: NSFont.systemFont(ofSize: 14)])
        let textHeight = min(max(ceil(bounding.height), 20), 480)
        let panelHeight = padding + buttonRowHeight + 10 + textHeight + padding

        textLabel.frame = NSRect(
            x: padding, y: padding + buttonRowHeight + 10, width: textWidth, height: textHeight)
        copyButton.frame = NSRect(x: padding, y: padding, width: 90, height: buttonRowHeight)
        retryButton.frame = NSRect(x: padding + 98, y: padding, width: 90, height: buttonRowHeight)

        let screen = NSScreen.screens.first { $0.frame.intersects(selectionRect) } ?? NSScreen.main
        let visibleFrame = screen?.visibleFrame ?? .zero
        let origin = PanelPositioner.origin(
            selection: selectionRect,
            panelSize: NSSize(width: panelWidth, height: panelHeight),
            screenVisibleFrame: visibleFrame)
        setFrame(NSRect(origin: origin, size: NSSize(width: panelWidth, height: panelHeight)),
                 display: true)
    }

    // MARK: - Actions

    @objc private func copyTranslation() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(translationText, forType: .string)
    }

    @objc private func retry() {
        onRetry?()
    }

    // MARK: - ปิด panel

    public override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            close()
        } else {
            super.keyDown(with: event)
        }
    }

    private func installClickMonitors() {
        // กัน monitor ซ้อนเมื่อ show ซ้ำ (เช่น retry บน panel ที่ยังเปิดอยู่)
        removeClickMonitors()
        // คลิกในแอปอื่น
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            self?.close()
        }
        // คลิกหน้าต่างอื่นของแอปเราเอง
        localClickMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            if let self, event.window !== self {
                self.close()
            }
            return event
        }
    }

    private func removeClickMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
        }
    }

    public override func close() {
        removeClickMonitors()
        super.close()
        // กันยิงซ้ำถ้า close() ถูกเรียกมากกว่าหนึ่งครั้ง (เช่น Esc แล้วโดนปิดซ้ำจากโค้ด)
        let callback = onClose
        onClose = nil
        callback?()
    }
}
