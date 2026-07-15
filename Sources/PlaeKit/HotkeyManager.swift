import Carbon.HIToolbox
import Foundation

/// ลงทะเบียน global hotkey ผ่าน Carbon — เรียก onPress บน main thread
@MainActor
public final class HotkeyManager {
    public var onPress: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    public init() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData else { return noErr }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { manager.onPress?() }
                }
                return noErr
            },
            1, &eventType, selfPointer, &eventHandler)
    }

    public func register(preset: HotkeyPreset) {
        unregister()
        let hotKeyID = EventHotKeyID(signature: OSType(0x504C_4145), id: 1) // "PLAE"
        let status = RegisterEventHotKey(
            preset.keyCode, preset.modifiers, hotKeyID,
            GetApplicationEventTarget(), 0, &hotKeyRef)
        if status != noErr {
            print("ลงทะเบียนคีย์ลัด \(preset.title) ไม่สำเร็จ (status \(status))")
        }
    }

    public func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }
    }
}
