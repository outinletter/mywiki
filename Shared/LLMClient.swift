import Foundation

/// 정리 로직이 쓰는 공통 LLM 인터페이스
protocol LLMClient {
    func listModels() async throws -> [String]
    func generateText(_ prompt: String) async throws -> String
    func generateJSON<T: Decodable>(_ prompt: String, schema: [String: Any], as type: T.Type) async throws -> T
    /// prefix는 요청마다 거의 같은 앞부분 (프롬프트 캐시를 지원하는 제공사가 따로 처리)
    func generateJSON<T: Decodable>(prefix: String, _ prompt: String, schema: [String: Any], as type: T.Type) async throws -> T
}

extension LLMClient {
    func generateJSON<T: Decodable>(prefix: String, _ prompt: String, schema: [String: Any], as type: T.Type) async throws -> T {
        try await generateJSON(prefix + "\n\n" + prompt, schema: schema, as: type)
    }
}

extension GeminiService: LLMClient {}

enum LLMProvider: String, CaseIterable, Identifiable {
    case groq, gemini, openai, claude
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .groq: String(localized: "Groq (무료 · 빠름)")
        case .gemini: String(localized: "Google Gemini")
        case .openai: String(localized: "ChatGPT (OpenAI)")
        case .claude: String(localized: "Claude (Anthropic)")
        }
    }
    var defaultModel: String {
        switch self {
        case .groq: "openai/gpt-oss-120b"
        case .gemini: GeminiService.defaultModel
        case .openai: "gpt-5-mini"
        case .claude: ClaudeService.defaultModel
        }
    }
    var keyAccount: String { rawValue }

    /// 키로 실제 사용 가능한 모델 목록에서 이 앱에 가장 알맞은 모델을 고른다
    func preferredModel(from list: [String]) -> String? {
        let order: [String] = switch self {
        case .groq: ["gpt-oss-120b", "gpt-oss", "llama-3.3-70b", "qwen", "llama-4", "70b"]
        case .gemini: ["flash-lite", "flash"]
        case .openai: ["gpt-5-mini", "mini", "gpt-5", "gpt-4"]
        case .claude: [ClaudeService.defaultModel, "haiku", "sonnet", "opus"]
        }
        for key in order { if let m = list.first(where: { $0.contains(key) }) { return m } }
        return list.first
    }
    var keyURL: URL {
        switch self {
        case .groq: URL(string: "https://console.groq.com/keys")!
        case .gemini: URL(string: "https://aistudio.google.com/apikey")!
        case .openai: URL(string: "https://platform.openai.com/api-keys")!
        case .claude: URL(string: "https://platform.claude.com/settings/keys")!
        }
    }

    func client(apiKey: String, model: String) throws -> any LLMClient {
        switch self {
        case .groq: try OpenAICompatibleService(baseURL: "https://api.groq.com/openai/v1", provider: "Groq", apiKey: apiKey, model: model)
        case .gemini: try GeminiService(apiKey: apiKey, model: model)
        case .openai: try OpenAICompatibleService(baseURL: "https://api.openai.com/v1", provider: "OpenAI", apiKey: apiKey, model: model)
        case .claude: try ClaudeService(apiKey: apiKey, model: model)
        }
    }
}

enum OpenAICompatibleError: LocalizedError {
    case missingKey(String)
    case http(String, Int, String)
    case badResponse(String)

    var errorDescription: String? {
        switch self {
        case .missingKey(let p): String(localized: "\(p) API 키가 없습니다. 설정에서 키를 입력하세요.")
        case .http(let p, 429, _): String(localized: "\(p) 사용 한도를 넘었습니다. 잠시 후 다시 시도하세요.")
        case .http(let p, 401, _): String(localized: "\(p) API 키가 올바르지 않습니다. 설정에서 확인하세요.")
        case .http(let p, let code, let m): String(localized: "\(p) 오류(\(code)): \(m)")
        case .badResponse(let p): String(localized: "\(p) 응답을 이해하지 못했습니다. 다시 시도하세요.")
        }
    }
}

/// OpenAI 호환 Chat Completions API (Groq 등)
struct OpenAICompatibleService: LLMClient {
    let baseURL: String
    let provider: String
    let apiKey: String
    var model: String

    init(baseURL: String, provider: String, apiKey: String?, model: String) throws {
        guard let apiKey, !apiKey.isEmpty else { throw OpenAICompatibleError.missingKey(provider) }
        self.baseURL = baseURL; self.provider = provider; self.apiKey = apiKey; self.model = model
    }

    func listModels() async throws -> [String] {
        var request = URLRequest(url: URL(string: "\(baseURL)/models")!)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw OpenAICompatibleError.http(provider, http.statusCode, errorMessage(json))
        }
        let ids = (json?["data"] as? [[String: Any]] ?? []).compactMap { $0["id"] as? String }
        let excluded = ["whisper", "tts", "guard", "playai", "orpheus", "embedding", "dall-e", "image", "audio",
                        "realtime", "transcribe", "moderation", "sora", "davinci", "babbage", "search", "codex", "instruct"]
        return ids.filter { id in !excluded.contains(where: id.contains) }.sorted()
    }

    func generateText(_ prompt: String) async throws -> String {
        try await call(prompt, json: false)
    }

    func generateJSON<T: Decodable>(_ prompt: String, schema: [String: Any], as type: T.Type) async throws -> T {
        let schemaText = String(data: (try? JSONSerialization.data(withJSONObject: schema)) ?? Data(), encoding: .utf8) ?? ""
        let text = try await call(prompt + "\n\n다음 JSON 스키마를 따르는 JSON 객체 하나만 출력하라(설명·코드블록 금지):\n\(schemaText)", json: true)
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"),
              let data = String(text[start...end]).data(using: .utf8),
              let value = try? JSONDecoder().decode(type, from: data) else { throw OpenAICompatibleError.badResponse(provider) }
        return value
    }

    private func call(_ prompt: String, json: Bool) async throws -> String {
        var body: [String: Any] = [
            "model": model,
            "messages": [["role": "user", "content": prompt]]
        ]
        if provider != "OpenAI" { body["temperature"] = 0.3 }   // OpenAI 최신 모델은 기본값만 허용
        if json { body["response_format"] = ["type": "json_object"] }
        if model.contains("gpt-oss") { body["reasoning_effort"] = "low" }   // 정리 작업은 얕은 추론으로 충분
        let bodyData = try JSONSerialization.data(withJSONObject: body)

        var lastError: Error = OpenAICompatibleError.badResponse(provider)
        for attempt in 0..<4 {
            var request = URLRequest(url: URL(string: "\(baseURL)/chat/completions")!)
            request.httpMethod = "POST"
            request.timeoutInterval = 60
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            request.httpBody = bodyData

            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            if status == 200 {
                let message = (obj?["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any]
                guard let text = message?["content"] as? String, !text.isEmpty else { throw OpenAICompatibleError.badResponse(provider) }
                return text
            }
            lastError = OpenAICompatibleError.http(provider, status, errorMessage(obj))
            // 모델 이름이 맞지 않으면(없거나 단종) 사용 가능한 모델로 바꿔 한 번 더 시도
            if (status == 404 || status == 400) && errorMessage(obj).localizedCaseInsensitiveContains("model"), attempt == 0,
               let list = try? await listModels(), let replacement = (provider == "OpenAI" ? LLMProvider.openai : .groq).preferredModel(from: list), replacement != model {
                var retry = self
                retry.model = replacement
                return try await retry.call(prompt, json: json)
            }
            guard (status == 429 || status >= 500), attempt < 3 else { throw lastError }
            // 분당 한도에 걸리면 서버가 알려 준 시간만큼 기다렸다가 다시 시도 (최대 40초)
            let wait = Double((response as? HTTPURLResponse)?.value(forHTTPHeaderField: "retry-after") ?? "") ?? Double(2 * (attempt + 1))
            try await Task.sleep(for: .seconds(min(max(wait, 1), 40)))
        }
        throw lastError
    }

    private func errorMessage(_ json: [String: Any]?) -> String {
        (json?["error"] as? [String: Any])?["message"] as? String ?? ""
    }
}
