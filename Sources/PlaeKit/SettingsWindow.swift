import AppKit

/// หน้าต่างตั้งค่า Plae — API key, model, ภาษาปลายทาง, hotkey
public final class SettingsWindowController: NSWindowController {
    public var onSaved: (() -> Void)?

    private let settings: SettingsStore
    private let apiKeyField = NSSecureTextField()
    private let modelField = NSComboBox()
    private let languageField = NSTextField()
    private let hotkeyPopup = NSPopUpButton()

    public init(settings: SettingsStore) {
        self.settings = settings
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 210),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "ตั้งค่า Plae"
        window.level = .floating
        window.isReleasedWhenClosed = false
        super.init(window: window)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("ไม่รองรับ init จาก coder") }

    private func buildUI() {
        guard let content = window?.contentView else { return }
        addRow(to: content, label: "9Router API key", field: apiKeyField, y: 160)
        addRow(to: content, label: "โมเดล", field: modelField, y: 120)
        addRow(to: content, label: "ภาษาปลายทาง", field: languageField, y: 80)
        addRow(to: content, label: "คีย์ลัด", field: hotkeyPopup, y: 40)
        hotkeyPopup.addItems(withTitles: HotkeyPresets.all.map(\.title))
        modelField.numberOfVisibleItems = 15
        // ใส่ key ใหม่แล้วออกจากช่อง → ดึงรายชื่อโมเดลใหม่
        NotificationCenter.default.addObserver(
            self, selector: #selector(loadModels),
            name: NSControl.textDidEndEditingNotification, object: apiKeyField)

        let saveButton = NSButton(title: "บันทึก", target: self, action: #selector(save))
        saveButton.bezelStyle = .rounded
        saveButton.keyEquivalent = "\r"
        saveButton.frame = NSRect(x: 340, y: 8, width: 84, height: 26)
        content.addSubview(saveButton)
    }

    private func addRow(to content: NSView, label: String, field: NSView, y: CGFloat) {
        let labelField = NSTextField(labelWithString: label)
        labelField.alignment = .right
        labelField.frame = NSRect(x: 16, y: y + 3, width: 140, height: 20)
        content.addSubview(labelField)
        field.frame = NSRect(x: 164, y: y, width: 260, height: 26)
        content.addSubview(field)
    }

    /// ดึงรายชื่อโมเดลจาก 9Router มาใส่ dropdown — ดึงไม่ได้ก็ยังพิมพ์ชื่อโมเดลเองได้
    @objc private func loadModels() {
        let apiKey = apiKeyField.stringValue
        guard !apiKey.isEmpty else { return }
        Task { @MainActor in
            do {
                let models = try await ModelList.fetch(apiKey: apiKey)
                self.modelField.removeAllItems()
                self.modelField.addItems(withObjectValues: models)
            } catch {
                print("ดึงรายชื่อโมเดลจาก 9Router ไม่สำเร็จ: \(error.localizedDescription)")
            }
        }
    }

    public func show() {
        apiKeyField.stringValue = settings.apiKey ?? ""
        modelField.stringValue = settings.model
        languageField.stringValue = settings.targetLanguage
        let index = HotkeyPresets.all.firstIndex { $0.id == settings.hotkeyPresetID } ?? 0
        hotkeyPopup.selectItem(at: index)
        loadModels()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func save() {
        settings.apiKey = apiKeyField.stringValue
        if !modelField.stringValue.isEmpty {
            settings.model = modelField.stringValue
        }
        if !languageField.stringValue.isEmpty {
            settings.targetLanguage = languageField.stringValue
        }
        let index = max(hotkeyPopup.indexOfSelectedItem, 0)
        settings.hotkeyPresetID = HotkeyPresets.all[index].id
        onSaved?()
        window?.close()
    }
}
