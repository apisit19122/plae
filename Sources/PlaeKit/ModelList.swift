import Foundation

/// รายชื่อโมเดลจาก 9Router (`GET /v1/models`) สำหรับ dropdown ในหน้าตั้งค่า
public enum ModelList {
    private static let endpoint = URL(string: "http://127.0.0.1:20128/v1/models")!

    private struct Response: Decodable {
        let data: [Model]
    }
    private struct Model: Decodable {
        let id: String
        let capabilities: Capabilities?
    }
    private struct Capabilities: Decodable {
        let vision: Bool?
    }

    /// คืนเฉพาะโมเดลที่รับภาพได้ — โมเดลที่ไม่บอก capability ถือว่าใช้ได้
    public static func parse(_ data: Data) throws -> [String] {
        try JSONDecoder().decode(Response.self, from: data).data
            .filter { $0.capabilities?.vision ?? true }
            .map(\.id)
    }

    public static func fetch(apiKey: String, session: URLSession = .shared) async throws -> [String] {
        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 10
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        guard statusCode == 200 else { throw TranslatorError.httpError(statusCode) }
        return try parse(data)
    }
}
