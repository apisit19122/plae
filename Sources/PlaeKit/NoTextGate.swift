import Foundation

/// สะสมข้อความจาก stream และกั๊กไว้ถ้ายังแยกไม่ออกว่าเป็น marker NO_TEXT หรือคำแปลจริง
public final class NoTextGate {
    public enum Result: Equatable {
        case noText
        case text(String)
    }

    private var buffer = ""
    private let marker = OpenRouterRequestBuilder.noTextMarker

    public init() {}

    /// ป้อน delta แล้วคืนข้อความสะสมที่ควรแสดง หรือ nil ถ้ายังต้องกั๊กไว้
    public func feed(_ delta: String) -> String? {
        buffer += delta
        let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        // ยังเป็น prefix ของ marker (รวมกรณีเท่ากับ marker พอดี) → กั๊กไว้ก่อน
        if marker.hasPrefix(trimmed) { return nil }
        return buffer
    }

    public func finish() -> Result {
        let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == marker { return .noText }
        return .text(buffer)
    }
}
