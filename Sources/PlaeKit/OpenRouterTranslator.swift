import Foundation

public final class OpenRouterTranslator: Translator {
    private let settings: SettingsStore
    private let session: URLSession
    // 9Router proxy บนเครื่อง (OpenAI-compatible) — ชื่อ class ยังเป็น OpenRouter เพราะ format เดียวกัน
    private let endpoint = URL(string: "http://127.0.0.1:20128/v1/chat/completions")!

    public init(settings: SettingsStore, session: URLSession = .shared) {
        self.settings = settings
        self.session = session
    }

    public func translate(imagePNG: Data, targetLanguage: String) -> AsyncThrowingStream<String, Error> {
        stream {
            try OpenRouterRequestBuilder.buildBody(
                model: self.settings.model, imagePNG: imagePNG, targetLanguage: targetLanguage)
        }
    }

    public func translate(text: String, targetLanguage: String) -> AsyncThrowingStream<String, Error> {
        stream {
            try OpenRouterRequestBuilder.buildBody(
                model: self.settings.model, text: text, targetLanguage: targetLanguage)
        }
    }

    private func stream(body: @escaping () throws -> Data) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let apiKey = self.settings.apiKey, !apiKey.isEmpty else {
                        throw TranslatorError.missingAPIKey
                    }
                    var request = URLRequest(url: self.endpoint)
                    request.httpMethod = "POST"
                    request.timeoutInterval = 60
                    request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.httpBody = try body()

                    let (bytes, response) = try await self.session.bytes(for: request)
                    let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
                    guard statusCode == 200 else {
                        throw TranslatorError.httpError(statusCode)
                    }
                    for try await line in bytes.lines {
                        if let delta = SSEParser.delta(fromLine: line) {
                            continuation.yield(delta)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
