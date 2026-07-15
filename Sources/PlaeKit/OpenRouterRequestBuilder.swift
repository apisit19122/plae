import Foundation

public enum OpenRouterRequestBuilder {
    /// marker ที่สั่งให้โมเดลตอบเมื่อภาพไม่มีข้อความ
    public static let noTextMarker = "NO_TEXT"

    private struct Body: Encodable {
        let model: String
        let stream: Bool
        let messages: [Message]
    }
    private struct Message: Encodable {
        let role: String
        let content: [Content]
    }
    private struct Content: Encodable {
        let type: String
        var text: String?
        var imageURL: ImageURL?

        enum CodingKeys: String, CodingKey {
            case type, text
            case imageURL = "image_url"
        }
    }
    private struct ImageURL: Encodable {
        let url: String
    }

    public static func buildBody(model: String, imagePNG: Data, targetLanguage: String) throws -> Data {
        let prompt = """
        อ่านข้อความทั้งหมดในภาพนี้ แล้วแปลเป็นภาษา\(targetLanguage) \
        ตอบเฉพาะคำแปลเท่านั้น ห้ามอธิบายหรือใส่ข้อความอื่นเพิ่ม \
        ถ้าไม่พบข้อความในภาพ ให้ตอบว่า \(noTextMarker) เท่านั้น
        """
        let body = Body(model: model, stream: true, messages: [
            Message(role: "user", content: [
                Content(type: "text", text: prompt),
                Content(type: "image_url",
                        imageURL: ImageURL(url: "data:image/png;base64,\(imagePNG.base64EncodedString())")),
            ]),
        ])
        return try JSONEncoder().encode(body)
    }
}
