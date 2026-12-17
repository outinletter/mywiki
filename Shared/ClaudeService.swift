import Foundation

enum ClaudeError: LocalizedError {
    case missingKey, badResponse, refused, truncated
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingKey: String(localized: "Claude API 키가 없습니다. 설정에서 키를 입력하세요.")
        case .badResponse: String(localized: "Claude 응답을 이해하지 못했습니다. 다시 시도하세요.")
        case .refused: String(localized: "Claude가 이 내용의 정리를 거절했습니다. 다른 제공사를 선택해 보세요.")
        case .truncated: String(localized: "Claude 답변이 너무 길어 잘렸습니다. 내용을 나눠서 담아 주세요.")
        case .http(429, _): String(localized: "Claude 사용 한도를 넘었습니다. 잠시 후 다시 시도하세요.")
        case .http(401, _): String(localized: "Claude API 키가 올바르지 않습니다. 설정에서 확인하세요.")
        case .http(529, _): String(localized: "Claude 서버가 혼잡합니다. 잠시 후 다시 시도하세요.")
        case .http(let code, let message): String(localized: "Claude 오류(\(code)): \(message)")
        }
    }
}

/// Anthropic Messages API (Swift 공식 SDK가 없어 HTTP로 직접 호출)
struct ClaudeService: LLMClient {
    static let defaultModel = "claude-haiku-5-5"   // 분류·정리에는 가장 저렴한 모델로 충분 (품질이 아쉬우면 설정에서 Sonnet·Opus)
    private static let base = "https://api.anthropic.com/v1"

    let apiKey: String
    let model: String

    init(apiKey: String?, model: String) throws {
        guard let apiKey, !apiKey.isEmpty else { throw ClaudeError.missingKey }
        self.apiKey = apiKey
        self.model = model.isEmpty ? Self.defaultModel : model
    }

    func listModels() async throws -> [String] {
        let json = try await send(request("models?limit=100"))
        return (json["data"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? String }
    }

    func generateText(_ prompt: String) async throws -> String {
        try await call(prompt, prefix: "", schema: nil)
    }

    func generateJSON<T: Decodable>(_ prompt: String, schema: [String: Any], as type: T.Type) async throws -> T {
        try await generateJSON(prefix: "", prompt, schema: schema, as: type)
    }

    func generateJSON<T: Decodable>(prefix: String, _ prompt: String, schema: [String: Any], as type: T.Type) async throws -> T {
        let text = try await call(prompt, prefix: prefix, schema: Self.jsonSchema(schema))
        guard let value = try? JSONDecoder().decode(type, from: Data(text.utf8)) else { throw ClaudeError.badResponse }
        return value
    }

    /// Gemini식 스키마(대문자 type)를 표준 JSON Schema로 바꾼다
    private static func jsonSchema(_ schema: [String: Any]) -> [String: Any] {
        var result = schema
        if let type = schema["type"] as? String { result["type"] = type.lowercased() }
        if let properties = schema["properties"] as? [String: [String: Any]] {
            result["properties"] = properties.mapValues(jsonSchema)
            result["additionalProperties"] = false
        }
        if let items = schema["items"] as? [String: Any] { result["items"] = jsonSchema(items) }
        return result
    }

    private func call(_ prompt: String, prefix: String, schema: [String: Any]?) async throws -> String {
        var body: [String: Any] = [
            "model": model,
            "max_tokens": 16000,
            "messages": [["role": "user", "content": prefix.isEmpty
                ? [["type": "text", "text": prompt]]
                // 앞부분을 캐시하면 같은 목록을 다시 보낼 때 입력 비용이 약 10분의 1
                : [["type": "text", "text": prefix, "cache_control": ["type": "ephemeral"]], ["type": "text", "text": prompt]]]]
        ]
        var output: [String: Any] = [:]
        // 정리 작업은 낮은 effort로 충분 (구형 모델은 effort를 받지 않는다)
        if !["haiku-4", "sonnet-4-5"].contains(where: model.contains) { output["effort"] = "low" }
        if let schema { output["format"] = ["type": "json_schema", "schema": schema] }
        if !output.isEmpty { body["output_config"] = output }

        var urlRequest = request("messages")
        // 안전 분류기가 거절하면 서버가 권장 모델로 이어서 답한다
        if ["opus-5", "sonnet-5-5", "fable"].contains(where: model.contains) {
            body["fallbacks"] = "default"
            urlRequest.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        }
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "content-type")
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)

        let json = try await send(urlRequest)
        switch json["stop_reason"] as? String {
        case "refusal": throw ClaudeError.refused
        case "max_tokens": throw ClaudeError.truncated
        default: break
        }
        let blocks = json["content"] as? [[String: Any]] ?? []
        let text = blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else { throw ClaudeError.badResponse }
        return text
    }

    private func request(_ path: String) -> URLRequest {
        var request = URLRequest(url: URL(string: "\(Self.base)/\(path)")!)
        request.timeoutInterval = 120
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        return request
    }

    /// 혼잡·한도 오류는 한 번 다시 시도
    private func send(_ request: URLRequest) async throws -> [String: Any] {
        for attempt in 0..<2 {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let json = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
            if status == 200 { return json }
            if attempt == 0 && (status == 429 || status >= 500) {
                try await Task.sleep(for: .seconds(2))
                continue
            }
            throw ClaudeError.http(status, (json["error"] as? [String: Any])?["message"] as? String ?? "")
        }
        throw ClaudeError.badResponse
    }
}
