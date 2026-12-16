import SwiftUI

/// 시사 소식 한 건 (한국어 위키백과 "새로 들어온 소식")
struct NewsItem: Codable, Hashable, Identifiable {
    var id: String { text }
    var text: String
    var url: String?
}

/// 위키백과 공식 피드에서 시사 소식을 주기적으로 받아 기기에 저장한다 (오프라인에서도 마지막 내용 표시)
@MainActor @Observable
final class NewsStore {
    static let interval: TimeInterval = 3 * 60 * 60

    private(set) var items: [NewsItem] = []
    private(set) var updated: Date?
    private(set) var isLoading = false
    private(set) var failed = false

    init() {
        if let data = UserDefaults.standard.data(forKey: "news.items") {
            items = (try? JSONDecoder().decode([NewsItem].self, from: data)) ?? []
        }
        updated = UserDefaults.standard.object(forKey: "news.updated") as? Date
    }

    func refreshIfStale() async {
        if let updated, Date.now.timeIntervalSince(updated) < Self.interval { return }
        await refresh()
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        // 피드는 UTC 날짜 기준이라 오늘 것이 아직 없으면 어제 것을 본다
        for daysAgo in 0...1 {
            guard let list = await Self.fetch(daysAgo: daysAgo), !list.isEmpty else { continue }
            items = list
            updated = .now
            failed = false
            UserDefaults.standard.set(try? JSONEncoder().encode(list), forKey: "news.items")
            UserDefaults.standard.set(updated, forKey: "news.updated")
            return
        }
        failed = true
    }

    private struct Feed: Decodable {
        struct Story: Decodable { let story: String }
        let news: [Story]?
    }

    private static func fetch(daysAgo: Int) async -> [NewsItem]? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: .now) else { return nil }
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        let path = String(format: "%04d/%02d/%02d", c.year!, c.month!, c.day!)
        guard let url = URL(string: "https://ko.wikipedia.org/api/rest_v1/feed/featured/\(path)") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("MyWiki/1.0 (iOS; personal knowledge app)", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let feed = try? JSONDecoder().decode(Feed.self, from: data) else { return nil }
        return feed.news?.map { parse($0.story) }
    }

    /// HTML 한 줄 → 글자만. 굵게 표시된 첫 링크를 관련 문서 주소로 쓴다
    private static func parse(_ html: String) -> NewsItem {
        var link: String?
        if let bold = html.range(of: #"<b[ >].*?href="\./[^"]+""#, options: .regularExpression),
           let href = html[bold].range(of: #"\./[^"]+"#, options: .regularExpression),
           let page = String(html[bold][href].dropFirst(2)).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) {
            link = "https://ko.m.wikipedia.org/wiki/\(page)"
        }
        var text = html.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "(사진)", with: "")
        for (entity, char) in [("&nbsp;", " "), ("&#160;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&amp;", "&")] {
            text = text.replacingOccurrences(of: entity, with: char)
        }
        return NewsItem(text: text.trimmed, url: link)
    }
}

/// 시사 탭
struct NewsView: View {
    @Environment(WikiStore.self) private var wiki
    @State private var news = NewsStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            List {
                if news.failed {
                    Label("새 소식을 받지 못했습니다. 인터넷 연결을 확인한 뒤 아래로 당겨 다시 시도하세요.",
                          systemImage: "wifi.exclamationmark")
                        .font(.callout)
                }
                if !news.items.isEmpty {
                    Section {
                        ForEach(news.items) { item in
                            VStack(alignment: .leading, spacing: 6) {
                                SelectableText(item.text)
                                if let s = item.url, let url = URL(string: s) {
                                    Link(destination: url) {
                                        Label("관련 문서", systemImage: "safari")
                                            .font(.subheadline)
                                            .frame(minHeight: 44)
                                    }
                                }
                            }
                        }
                    } footer: {
                        VStack(alignment: .leading) {
                            if let updated = news.updated {
                                Text("마지막 갱신 \(updated.formatted(date: .abbreviated, time: .shortened))")
                            }
                            Text("출처: 한국어 위키백과 \"새로 들어온 소식\" · CC BY-SA 4.0")
                        }
                    }
                }
            }
            .themedBackground()
            .navigationTitle("시사")
            .refreshable { await news.refresh() }
            .toolbar {
                Button("새로고침", systemImage: "arrow.clockwise") { Task { await news.refresh() } }
                    .disabled(news.isLoading)
                    .keyboardShortcut("r", modifiers: .command)
            }
            .overlay {
                if news.items.isEmpty {
                    if news.isLoading {
                        ProgressView("소식을 받는 중…")
                    } else if !news.failed {
                        ContentUnavailableView("아직 소식이 없습니다", systemImage: "newspaper")
                    }
                }
            }
            // 화면이 열려 있는 동안, 다시 켜질 때, 연결이 돌아올 때마다 3시간이 지났으면 갱신
            .task(id: "\(scenePhase == .active)-\(wiki.isOnline)") {
                guard scenePhase == .active, wiki.isOnline else { return }
                while !Task.isCancelled {
                    await news.refreshIfStale()
                    try? await Task.sleep(for: .seconds(15 * 60))
                }
            }
        }
    }
}
