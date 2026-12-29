import AppKit

/// หน้าต่างแปลข้อความ ไทย → อังกฤษ — พิมพ์หรือวางแล้วแปลให้เองเมื่อหยุดพิมพ์
public final class TextTranslateWindowController: NSWindowController, NSTextViewDelegate {
    let inputView = NSTextView()
    let outputView = NSTextView()
    let copyButton = NSButton(title: "คัดลอก", target: nil, action: #selector(copyTranslation))
    let retryButton = NSButton(title: "ลองใหม่", target: nil, action: #selector(retry))

    private let translator: Translator
    private let typingDelay: Duration
    private let placeholder = NSTextField(labelWithString: "พิมพ์หรือวางที่นี่…")
    private var translateTask: Task<Void, Never>?

    public init(translator: Translator, typingDelay: Duration = .milliseconds(600)) {
        self.translator = translator
        self.typingDelay = typingDelay
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 340),
            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = "แปลข้อความ"
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 480, height: 220)
        super.init(window: window)
        buildUI()
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("ไม่รองรับ init จาก coder") }

    public func show() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(inputView)
    }

    // MARK: - Layout

    private func buildUI() {
        guard let content = window?.contentView else { return }
        inputView.delegate = self
        inputView.allowsUndo = true
        outputView.isEditable = false
        copyButton.isEnabled = false
        retryButton.isHidden = true
        for button in [copyButton, retryButton] {
            button.target = self
            button.bezelStyle = .rounded
        }

        let columns = NSStackView(views: [
            makeColumn(title: "ไทย", textView: inputView),
            makeColumn(title: "อังกฤษ", textView: outputView),
        ])
        columns.distribution = .fillEqually
        columns.spacing = 12

        placeholder.textColor = .placeholderTextColor
        placeholder.font = inputView.font
        placeholder.sizeToFit()
        // +3 ชดเชย padding ของ text container ให้ตัวอักษรเริ่มตรงกับเคอร์เซอร์
        placeholder.setFrameOrigin(NSPoint(
            x: inputView.textContainerInset.width + 3, y: inputView.textContainerInset.height))
        inputView.addSubview(placeholder)

        let buttons = NSStackView(views: [retryButton, copyButton])
        for view in [columns, buttons] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            columns.topAnchor.constraint(equalTo: content.topAnchor, constant: 14),
            columns.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            columns.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            buttons.topAnchor.constraint(equalTo: columns.bottomAnchor, constant: 10),
            buttons.trailingAnchor.constraint(equalTo: columns.trailingAnchor),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -14),
        ])
    }

    private func makeColumn(title: String, textView: NSTextView) -> NSView {
        textView.font = .systemFont(ofSize: 15)
        textView.isRichText = false
        textView.textContainerInset = NSSize(width: 6, height: 8)
        textView.isVerticallyResizable = true
        textView.autoresizingMask = .width
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.setAccessibilityLabel(title)

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder

        let column = NSStackView(views: [NSTextField(labelWithString: title), scrollView])
        column.orientation = .vertical
        column.alignment = .leading
        column.spacing = 6
        scrollView.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        return column
    }

    // MARK: - แปล

    public func textDidChange(_ notification: Notification) {
        placeholder.isHidden = !inputView.string.isEmpty
        translate(after: typingDelay)
    }

    private func translate(after delay: Duration) {
        translateTask?.cancel()
        copyButton.isEnabled = false
        retryButton.isHidden = true
        let text = inputView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            outputView.string = ""
            return
        }
        translateTask = Task { [weak self] in
            do {
                try await Task.sleep(for: delay)
                try await self?.stream(text)
            } catch {
                // ถูกยกเลิกเพราะข้อความเปลี่ยน — รอบใหม่เป็นเจ้าของหน้าจอแล้ว
                guard !Task.isCancelled else { return }
                self?.outputView.string = "เกิดข้อผิดพลาด: \(error.localizedDescription)"
                self?.retryButton.isHidden = false
            }
        }
    }

    private func stream(_ text: String) async throws {
        outputView.string = "กำลังแปล…"
        var translation = ""
        for try await delta in translator.translate(text: text, targetLanguage: "อังกฤษ") {
            try Task.checkCancellation()
            translation += delta
            outputView.string = translation
        }
        // stream จบเงียบ ๆ ได้เมื่อ task ถูกยกเลิก ต้องเช็กซ้ำก่อนถือว่าแปลเสร็จ
        try Task.checkCancellation()
        guard !translation.isEmpty else { throw TranslatorError.emptyReply }
        copyButton.isEnabled = true
    }

    // MARK: - Actions

    @objc private func copyTranslation() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(outputView.string, forType: .string)
    }

    @objc private func retry() {
        translate(after: .zero)
    }
}
