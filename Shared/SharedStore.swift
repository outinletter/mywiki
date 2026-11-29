import Foundation

/// 앱과 공유 확장이 함께 쓰는 저장소 (App Group 컨테이너의 JSON 파일)
enum SharedStore {
    static let appGroup = "group.com.addvalue.mywiki"

    static var containerURL: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? URL.documentsDirectory
    }
    static var inboxURL: URL { containerURL.appending(path: "inbox.json") }
    static var wikiURL: URL { containerURL.appending(path: "wiki.json") }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.prettyPrinted, .sortedKeys]; return e
    }()
    private static let decoder: JSONDecoder = {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d
    }()

    // MARK: 대기열 (확장과 앱이 동시에 접근할 수 있어 NSFileCoordinator 사용)

    static func appendToInbox(_ item: InboxItem) {
        updateInbox { $0.append(item) }
    }

    static func loadInbox() -> [InboxItem] {
        var items: [InboxItem] = []
        NSFileCoordinator().coordinate(readingItemAt: inboxURL, options: [], error: nil) { url in
            items = read([InboxItem].self, from: url) ?? []
        }
        return items
    }

    static func removeFromInbox(id: UUID) {
        updateInbox { $0.removeAll { $0.id == id } }
    }

    private static func updateInbox(_ change: (inout [InboxItem]) -> Void) {
        NSFileCoordinator().coordinate(writingItemAt: inboxURL, options: [], error: nil) { url in
            var items = read([InboxItem].self, from: url) ?? []
            change(&items)
            write(items, to: url)
        }
    }

    // MARK: 지식사전

    static func loadTopics() -> [WikiTopic] { read([WikiTopic].self, from: wikiURL) ?? [] }
    static func saveTopics(_ topics: [WikiTopic]) { write(topics, to: wikiURL) }

    static func exportData(_ topics: [WikiTopic]) -> Data { (try? encoder.encode(topics)) ?? Data() }

    private static func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(type, from: data)
    }
    private static func write<T: Encodable>(_ value: T, to url: URL) {
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
