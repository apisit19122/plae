import Foundation

public protocol Translator {
    /// ส่งภาพไปอ่าน+แปล คืน stream ของข้อความ delta
    func translate(imagePNG: Data, targetLanguage: String) -> AsyncThrowingStream<String, Error>
    /// ส่งข้อความไปแปล คืน stream ของข้อความ delta
    func translate(text: String, targetLanguage: String) -> AsyncThrowingStream<String, Error>
}

public enum TranslatorError: LocalizedError, Equatable {
    case missingAPIKey
    case httpError(Int)
    case emptyReply

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "ยังไม่ได้ตั้งค่า API key — เปิดตั้งค่าแล้วใส่ 9Router API key ก่อนครับ"
        case .httpError(let code):
            return "เซิร์ฟเวอร์ตอบกลับผิดพลาด (HTTP \(code))"
        case .emptyReply:
            return "เซิร์ฟเวอร์ไม่ได้ส่งคำแปลกลับมา"
        }
    }
}
