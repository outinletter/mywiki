import Foundation

/// 한국어 위키백과 공식 REST API로 요약을 가져온다 (스크래핑 아님).
/// 정책상 앱을 밝히는 User-Agent를 붙이고, 항목당 필요할 때만 호출한다.
enum WikipediaService {
    private static let host = "https://ko.wikipedia.org"
    private static let userAgent = "MyWiki/1.0 (iOS; personal knowledge app)"

    static func plainTitle(_ title: String) -> String {
        title.replacingOccurrences(of: #"\s*\([A-Za-z0-9 .,&'’\-]+\)"#, with: "", options: .regularExpression)
    }

    /// 제목으로 요약을 찾고, 정확히 없으면 제목 검색 1순위로 다시 찾는다
    static func summary(for title: String) async -> WikipediaSummary? {
        // "아이작 뉴턴(Isaac Newton)"처럼 병기한 영문은 빼고 찾는다
        let title = plainTitle(title)
        if let s = await fetchSummary(title) { return s }
        guard let best = await searchTitle(title), best != title else { return nil }
        return await fetchSummary(best)
    }

    private static func fetchSummary(_ title: String) async -> WikipediaSummary? {
        guard let encoded = title.replacingOccurrences(of: " ", with: "_")
                .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))),
              let url = URL(string: "\(host)/api/rest_v1/page/summary/\(encoded)"),
              let json = await getJSON(url),
              (json["type"] as? String) == "standard",          // 동음이의 문서 등은 제외
              let extract = json["extract"] as? String, !extract.isEmpty else { return nil }
        let pageURL = ((json["content_urls"] as? [String: Any])?["mobile"] as? [String: Any])?["page"] as? String
            ?? "\(host)/wiki/\(encoded)"
        let thumb = (json["thumbnail"] as? [String: Any])?["source"] as? String
        var summary = WikipediaSummary(title: json["title"] as? String ?? title, extract: extract, url: pageURL, thumbnail: thumb)
        if let thumb, let u = URL(string: thumb),
           let (data, response) = try? await URLSession.shared.data(from: u),
           (response as? HTTPURLResponse)?.statusCode == 200, data.count < 400_000 {
            summary.thumbnailData = data
        }
        return summary
    }

    private static func searchTitle(_ query: String) async -> String? {
        var comps = URLComponents(string: "\(host)/w/rest.php/v1/search/title")!
        comps.queryItems = [URLQueryItem(name: "q", value: query), URLQueryItem(name: "limit", value: "1")]
        guard let url = comps.url, let json = await getJSON(url) else { return nil }
        return (json["pages"] as? [[String: Any]])?.first?["title"] as? String
    }

    private static func getJSON(_ url: URL) async -> [String: Any]? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue(userAgent, forHTTPHeaderField: "Api-User-Agent")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}
