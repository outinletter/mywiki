import Foundation

/// YouTube 영상의 자막을 받아 온다 (공식 API가 없어 모바일 앱이 쓰는 비공식 주소를 사용 — 주소가 바뀌면 실패할 수 있다)
enum YouTubeTranscript {
    struct Result { let title: String; let channel: String; let description: String; let text: String }

    enum Failure: Error { case unavailable, noCaptions }

    /// 주소 또는 짧은 글 속에서 영상 ID를 찾는다
    static func videoID(in string: String?) -> String? {
        guard let string else { return nil }
        let pattern = #"(?:youtube\.com/(?:watch\?(?:[^\s#]*&)?v=|shorts/|live/|embed/)|youtu\.be/)([A-Za-z0-9_-]{11})"#
        guard let r = string.range(of: pattern, options: .regularExpression) else { return nil }
        let match = String(string[r])
        return String(match.suffix(11))
    }

    static func watchURL(_ id: String) -> String { "https://www.youtube.com/watch?v=\(id)" }

    /// 자막 전문을 maxChars 안으로 줄여 돌려준다 (길면 영상 전체에서 고르게 뽑는다)
    static func fetch(id: String, maxChars: Int = 12000) async throws -> Result {
        var request = URLRequest(url: URL(string: "https://www.youtube.com/youtubei/v1/player?prettyPrint=false")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("com.google.android.youtube/20.10.38 (Linux; U; Android 14) gzip", forHTTPHeaderField: "User-Agent")
        let body: [String: Any] = [
            "context": ["client": ["clientName": "ANDROID", "clientVersion": "20.10.38", "androidSdkVersion": 34, "hl": "ko"]],
            "videoId": id
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (json["playabilityStatus"] as? [String: Any])?["status"] as? String == "OK" else { throw Failure.unavailable }

        let details = json["videoDetails"] as? [String: Any] ?? [:]
        let tracks = ((json["captions"] as? [String: Any])?["playerCaptionsTracklistRenderer"] as? [String: Any])?["captionTracks"] as? [[String: Any]] ?? []
        guard let track = pick(tracks), let base = track["baseUrl"] as? String, let url = URL(string: base) else { throw Failure.noCaptions }

        var captionRequest = URLRequest(url: url)
        captionRequest.timeoutInterval = 20
        captionRequest.setValue("com.google.android.youtube/20.10.38", forHTTPHeaderField: "User-Agent")
        let (xml, _) = try await URLSession.shared.data(for: captionRequest)
        let text = parse(String(decoding: xml, as: UTF8.self))
        guard text.count > 30 else { throw Failure.noCaptions }
        return Result(title: details["title"] as? String ?? "",
                      channel: details["author"] as? String ?? "",
                      description: String((details["shortDescription"] as? String ?? "").prefix(800)),
                      text: sample(text, maxChars: maxChars))
    }

    /// 한국어 → 영어 → 그 밖의 순, 같은 언어면 사람이 만든 자막(asr 아님) 우선
    private static func pick(_ tracks: [[String: Any]]) -> [String: Any]? {
        func score(_ t: [String: Any]) -> Int {
            let lang = (t["languageCode"] as? String) ?? ""
            let manual = (t["kind"] as? String) != "asr"
            return (lang.hasPrefix("ko") ? 20 : lang.hasPrefix("en") ? 10 : 0) + (manual ? 5 : 0)
        }
        return tracks.max { score($0) < score($1) }
    }

    private static func parse(_ xml: String) -> String {
        var lines: [String] = []
        var rest = xml[...]
        while let open = rest.range(of: "<p ", options: .literal),
              let close = rest.range(of: "</p>", range: open.upperBound..<rest.endIndex) {
            let inner = rest[open.upperBound..<close.lowerBound]
            if let gt = inner.firstIndex(of: ">") {
                let line = decode(String(inner[inner.index(after: gt)...])
                    .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression))
                    .replacingOccurrences(of: "\n", with: " ")
                    .trimmingCharacters(in: .whitespaces)
                if !line.isEmpty { lines.append(line) }
            }
            rest = rest[close.upperBound...]
        }
        return lines.joined(separator: " ")
    }

    private static func decode(_ s: String) -> String {
        var out = s
        for (e, c) in [("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&nbsp;", " ")] {
            out = out.replacingOccurrences(of: e, with: c)
        }
        while let r = out.range(of: #"&#(\d+);"#, options: .regularExpression) {
            let digits = out[r].dropFirst(2).dropLast()
            let ch = UInt32(digits).flatMap(UnicodeScalar.init).map(String.init) ?? ""
            out.replaceSubrange(r, with: ch)
        }
        return out
    }

    /// 길면 앞·중간·뒤에서 고르게 6토막을 뽑는다
    private static func sample(_ text: String, maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let parts = 6, piece = maxChars / parts
        let chars = Array(text)
        let stride = (chars.count - piece) / (parts - 1)
        return (0..<parts).map { String(chars[$0 * stride ..< min($0 * stride + piece, chars.count)]) }.joined(separator: " … ")
    }
}
