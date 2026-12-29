import AppKit

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let settings = SettingsStore()
    private lazy var translator: Translator = OpenRouterTranslator(settings: settings)
    private let capturer = ScreenCapturer()
    private let hotkey = HotkeyManager()
    private var regionSelector: RegionSelector?
    private var panel: ResultPanel?
    private var streamTask: Task<Void, Never>?
    private var lastCapture: Data?
    private lazy var settingsWindow: SettingsWindowController = {
        let controller = SettingsWindowController(settings: settings)
        controller.onSaved = { [weak self] in
            self?.registerHotkey()
            self?.rebuildStatusMenu()
        }
        return controller
    }()
    private lazy var textWindow = TextTranslateWindowController(translator: translator)

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = Self.makeMainMenu()
        setupStatusItem()
        hotkey.onPress = { [weak self] in self?.startTranslation() }
        registerHotkey()
        print("Plae พร้อมใช้งาน — กด \(currentPreset().title) เพื่อแปลจากหน้าจอ")
    }

    private func currentPreset() -> HotkeyPreset {
        HotkeyPresets.preset(id: settings.hotkeyPresetID)
    }

    private func registerHotkey() {
        hotkey.register(preset: currentPreset())
    }

    /// แอป menu bar ไม่แสดงเมนูนี้ แต่ต้องมีไว้ให้คีย์ลัดแก้ไขข้อความ (⌘V ฯลฯ) ทำงานในช่องข้อความ
    static func makeMainMenu() -> NSMenu {
        let edit = NSMenu(title: "แก้ไข")
        edit.addItem(withTitle: "เลิกทำ", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "ทำซ้ำ", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "ตัด", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "คัดลอก", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "วาง", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "เลือกทั้งหมด", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let editItem = NSMenuItem()
        editItem.submenu = edit
        let menu = NSMenu()
        menu.addItem(editItem)
        return menu
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "character.bubble", accessibilityDescription: "Plae")
        statusItem = item
        rebuildStatusMenu()
    }

    private func rebuildStatusMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(
            title: "แปลจากหน้าจอ (\(currentPreset().title))",
            action: #selector(menuTranslate), keyEquivalent: ""))
        menu.addItem(NSMenuItem(
            title: "แปลข้อความ…", action: #selector(menuTranslateText), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "ตั้งค่า…", action: #selector(menuOpenSettings), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "ออกจาก Plae", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        for menuItem in menu.items where menuItem.action != #selector(NSApplication.terminate(_:)) {
            menuItem.target = self
        }
        statusItem?.menu = menu
    }

    @objc private func menuTranslate() { startTranslation() }
    @objc private func menuTranslateText() {
        guard settings.apiKey?.isEmpty == false else {
            openSettings()
            return
        }
        textWindow.show()
    }
    @objc private func menuOpenSettings() { openSettings() }

    // MARK: - Flow หลัก

    private func startTranslation() {
        // กันการกดคีย์ลัดซ้อนระหว่างที่ยังลากครอบพื้นที่ค้างอยู่ (ไม่งั้น completion เก่าจะหลุดและ overlay ค้าง)
        guard regionSelector == nil else { return }
        guard settings.apiKey?.isEmpty == false else {
            openSettings()
            return
        }
        streamTask?.cancel()
        panel?.close()
        panel = nil
        let selector = RegionSelector()
        regionSelector = selector
        selector.begin { [weak self] rect in
            guard let self else { return }
            self.regionSelector = nil
            if let rect { self.beginTranslation(of: rect) }
        }
    }

    private func beginTranslation(of rect: CGRect) {
        // กันปุ่มลองใหม่ส่งภาพเก่าข้ามรอบ
        lastCapture = nil
        let panel = ResultPanel()
        panel.onRetry = { [weak self] in self?.retryLast(rect: rect) }
        panel.onClose = { [weak self] in self?.streamTask?.cancel() }
        panel.show(for: rect)
        self.panel = panel
        streamTask = Task { [weak self] in
            guard let self else { return }
            do {
                let png = try await self.capturer.capture(globalRect: rect)
                self.lastCapture = png
                await self.stream(png: png)
            } catch CaptureError.noPermission {
                self.panel?.close()
                self.showPermissionHelp()
            } catch {
                // ยังไม่มี capture ที่ใช้ retry ได้ในขั้นนี้ ไม่ต้องแสดงปุ่มลองใหม่
                self.panel?.showError(error.localizedDescription, canRetry: false)
            }
        }
    }

    private func retryLast(rect: CGRect) {
        guard let png = lastCapture else { return }
        panel?.show(for: rect)
        streamTask?.cancel()
        streamTask = Task { [weak self] in
            await self?.stream(png: png)
        }
    }

    private func stream(png: Data) async {
        let gate = NoTextGate()
        do {
            for try await delta in translator.translate(
                imagePNG: png, targetLanguage: settings.targetLanguage) {
                if let text = gate.feed(delta) {
                    panel?.setText(text)
                }
            }
            switch gate.finish() {
            case .noText:
                panel?.showInfo("ไม่พบข้อความในภาพ")
            case .text(let text):
                panel?.setText(text)
            }
        } catch is CancellationError {
            // ถูกยกเลิกเพราะเริ่มแปลรอบใหม่ — ไม่ต้องทำอะไร
        } catch {
            panel?.showError(error.localizedDescription)
        }
    }

    // MARK: - Settings / permission

    func openSettings() {
        settingsWindow.show()
    }

    private func showPermissionHelp() {
        let alert = NSAlert()
        alert.messageText = "Plae ต้องการสิทธิ์บันทึกหน้าจอ"
        alert.informativeText = """
        เปิด System Settings → Privacy & Security → Screen & System Audio Recording \
        แล้วเปิดสิทธิ์ให้ Plae (หรือ Terminal ถ้ารันผ่าน swift run) จากนั้นเปิดแอปใหม่อีกครั้ง
        """
        alert.addButton(withTitle: "เปิด System Settings")
        alert.addButton(withTitle: "ปิด")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
}
