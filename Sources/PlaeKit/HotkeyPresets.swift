import Carbon.HIToolbox

public struct HotkeyPreset: Equatable {
    public let id: String
    public let title: String
    public let keyCode: UInt32
    public let modifiers: UInt32
}

public enum HotkeyPresets {
    public static let all: [HotkeyPreset] = [
        HotkeyPreset(id: "opt-cmd-t", title: "⌥⌘T",
                     keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(optionKey | cmdKey)),
        HotkeyPreset(id: "ctrl-cmd-t", title: "⌃⌘T",
                     keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(controlKey | cmdKey)),
        HotkeyPreset(id: "opt-cmd-l", title: "⌥⌘L",
                     keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(optionKey | cmdKey)),
    ]

    public static func preset(id: String) -> HotkeyPreset {
        all.first { $0.id == id } ?? all[0]
    }
}
