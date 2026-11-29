import Foundation

enum GeminiError: LocalizedError {
    case missingKey
    case http(Int, String)
    case badResponse

    var errorDescription: String? {
        switch self {
        case .missingKey:
            return String(localized: "Gemini API 키가 없습니다. 설정에서 Google AI Studio 키를 입력하세요.")
        case .http(429, _):
            return String(localized: "Gemini 사용 한도를 넘었습니다. 잠시 후 다시 시도하거나 설정에서 다른 모델을 고르세요.")
        case .http(503, _):
            return String(localized: "Gemini 서버가 혼잡합니다. 잠시 후 다시 시도하세요.")
        case .http(let code, let message):
            return String(localized: "Gemini 오류(\(code)): \(message)")
        case .badResponse:
            return String(localized: "Gemini 응답을 이해하지 못했습니다. 다시 시도하세요.")
        }
    }
}

/// Google AI Studio (Gemini) API 호출. 혼잡·한도 오류 시 재시도 후 다른 flash 모델로 전환.
struct GeminiService {
    static let defaultModel = "gemini-3.8-flash"
    private static let base = "https://generativelanguage.googleapis.com/v1beta"

    let apiKey: String
    let model: String

    init(apiKey: String?, model: String) throws {
        guard let apiKey, !apiKey.isEmpty else { throw GeminiError.missingKey }
        self.apiKey = apiKey
        self.model = model.isEmpty ? Self.defaultModel : model
    }

    func listModels() async throws -> [String] {
        var request = URLRequest(url: URL(string: "\(Self.base)/models?pageSize=200")!)
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        let (data, response) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw GeminiError.http(http.statusCode, (json?["error"] as? [String: Any])?["message"] as? String ?? "")
        }
        let models = json?["models"] as? [[String: Any]] ?? []
        return models.compactMap { m -> String? in
            guard let name = (m["name"] as? String)?.replacingOccurrences(of: "models/", with: ""),
                  name.hasPrefix("gemini"),
                  (m["supportedGenerationMethods"] as? [String])?.contains("generateContent") == true else { return nil }
            return name
        }
    }

    func generateText(_ prompt: String) async throws -> String {
        try await call(body: ["contents": [["role": "user", "parts": [["text": prompt]]]]])
    }

    func generateJSON<T: Decodable>(_ prompt: String, schema: [String: Any], as type: T.Type) async throws -> T {
        let text = try await call(body: [
            "contents": [["role": "user", "parts": [["text": prompt]]]],
            "generationConfig": ["responseMimeType": "application/json", "responseSchema": schema]
        ])
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"),
              let data = String(text[start...end]).data(using: .utf8),
              let value = try? JSONDecoder().decode(type, from: data) else { throw GeminiError.badResponse }
        return value
    }

    private func call(body: [String: Any]) async throws -> String {
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        var candidates = [model]
        var lastError: Error = GeminiError.badResponse

        var index = 0
        while index < candidates.count && index < 3 {
            let current = candidates[index]
            attempts: for attempt in 0..<2 {
                var request = URLRequest(url: URL(string: "\(Self.base)/models/\(current):generateContent")!)
                request.httpMethod = "POST"
                request.timeoutInterval = 60
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
                request.httpBody = bodyData

                let (data, response) = try await URLSession.shared.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]

                if status == 200 {
                    let parts = ((json?["candidates"] as? [[String: Any]])?.first?["content"] as? [String: Any])?["parts"] as? [[String: Any]]
                    let text = parts?.compactMap { $0["text"] as? String }.joined() ?? ""
                    guard !text.isEmpty else { throw GeminiError.badResponse }
                    return text
                }
                let message = (json?["error"] as? [String: Any])?["message"] as? String ?? ""
                lastError = GeminiError.http(status, message)
                switch status {
                case 503, 429:
                    if attempt == 0 { try await Task.sleep(for: .seconds(1.5)) }
                case 404:
                    break attempts
                default:
                    throw lastError
                }
            }
            // 다음 후보 모델 준비 (처음 실패했을 때 한 번만 목록 조회)
            if candidates.count == 1, let list = try? await listModels() {
                candidates += list.filter {
                    $0 != model && $0.contains("flash")
                    && !["image", "tts", "audio", "live", "preview", "exp"].contains(where: $0.contains)
                }
            }
            index += 1
        }
        throw lastError
    }
}
