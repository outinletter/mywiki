import Foundation

/// 출처 링크
struct SourceLink: Codable, Hashable, Identifiable {
    var id: String { url }
    var title: String
    var url: String
}

/// 한 번의 공유(질문·답변)로 쌓인 기록
struct WikiEntry: Codable, Hashable, Identifiable {
    var id = UUID()
    var question: String
    var content: String
    var sources: [SourceLink] = []
    var created = Date()
}

/// 사용자가 항목에 남긴 피드백 (이후 정리에도 계속 반영됨)
struct FeedbackNote: Codable, Hashable, Identifiable {
    var id = UUID()
    var text: String
    var created = Date()
}

/// 지식사전 항목 (큰분류 › 세분류 › 제목)
struct WikiTopic: Codable, Hashable, Identifiable {
    var id = UUID()
    var category: String
    var subcategory: String
    var title: String
    var overview: String
    var entries: [WikiEntry]
    var feedback: [FeedbackNote] = []
    var wikipedia: WikipediaSummary?
    var created = Date()
    var updated = Date()

    var allSources: [SourceLink] {
        var seen = Set<String>()
        return entries.flatMap(\.sources).filter { seen.insert($0.url).inserted }
    }
}

/// 위키백과 요약 (CC BY-SA — 출처·라이선스 표기 필수)
struct WikipediaSummary: Codable, Hashable {
    var title: String
    var extract: String
    var url: String
    var thumbnail: String?
    var thumbnailData: Data?   // 오프라인에서도 보이도록 이미지 자체를 저장
    var fetched = Date()
}

/// 공유 확장이 넣어두고, 앱이 열릴 때 정리하는 대기열 항목
struct InboxItem: Codable, Hashable, Identifiable {
    var id = UUID()
    var text: String
    var url: String?
    var note: String?
    /// 직접 입력해 저장한 질문 (온라인일 때 검색·정리)
    var question: String?
    var created = Date()
}

enum GoogleURL {
    /// google.com/search?q=... 주소에서 검색어를 꺼낸다
    static func query(from urlString: String?) -> String? {
        guard let urlString, let comps = URLComponents(string: urlString),
              let host = comps.host, host.contains("google.") else { return nil }
        return comps.queryItems?.first(where: { $0.name == "q" })?.value?
            .replacingOccurrences(of: "+", with: " ")
    }
}
