import Foundation
import Observation
import Network

struct SubcategoryNode: Identifiable { var id: String { name }; let name: String; let topics: [WikiTopic] }
struct CategoryNode: Identifiable { var id: String { name }; let name: String; let subs: [SubcategoryNode] }

/// MyWiki 상태와 정리 작업 (공유 대기열 처리 · 병합 · 피드백 반영 · 전체 재정리)
@MainActor @Observable
final class WikiStore {
    var topics: [WikiTopic] = []
    /// 아직 정리하지 못한 대기열 (오프라인 질문 포함)
    var pending: [InboxItem] = []
    var pendingCount: Int { pending.count }
    /// 사용자가 앱에서 담을 때마다 증가 — 홈 화면이 검색어·분류 필터를 풀어 새 항목이 보이게 한다
    var addedCount = 0
    var isWorking = false
    var status = ""
    var errorMessage: String?
    var successCount = 0

    // 설정
    // 앱과 공유 확장이 같은 설정을 보도록 App Group UserDefaults 사용
    private static let defaults = UserDefaults(suiteName: SharedStore.appGroup) ?? .standard

    var provider: LLMProvider {
        didSet {
            Self.defaults.set(provider.rawValue, forKey: "provider")
            apiKey = Keychain.get(provider.keyAccount) ?? ""
            model = Self.defaults.string(forKey: "model.\(provider.rawValue)") ?? provider.defaultModel
        }
    }
    var model: String { didSet { Self.defaults.set(model, forKey: "model.\(provider.rawValue)") } }
    var styleGuide: String { didSet { Self.defaults.set(styleGuide, forKey: "styleGuide") } }
    var theme: AppTheme = AppTheme(rawValue: WikiStore.defaults.string(forKey: "theme") ?? "") ?? .light {
        didSet { Self.defaults.set(theme.rawValue, forKey: "theme") }
    }
    var apiKey: String { didSet { Keychain.set(apiKey, for: provider.keyAccount) } }

    init() {
        let p = LLMProvider(rawValue: Self.defaults.string(forKey: "provider") ?? "") ?? .groq
        provider = p
        model = Self.defaults.string(forKey: "model.\(p.rawValue)") ?? p.defaultModel
        styleGuide = Self.defaults.string(forKey: "styleGuide") ?? ""
        apiKey = Keychain.get(p.keyAccount) ?? ""
        topics = SharedStore.loadTopics()
        refreshInboxCount()
        // 정리 규칙이 바뀐 버전으로 처음 열면 기존 항목도 한 번 자동 정리
        if !Self.defaults.bool(forKey: "tidyRulesV2") {
            Self.defaults.set(Self.tidyThreshold, forKey: "newSinceTidy")
            Self.defaults.set(true, forKey: "tidyRulesV2")
        }
    }

    // MARK: 조회

    func topic(_ id: UUID) -> WikiTopic? { topics.first { $0.id == id } }

    func tree(filter: String) -> [CategoryNode] {
        let q = filter.trimmingCharacters(in: .whitespaces)
        let shown = q.isEmpty ? topics : topics.filter {
            $0.title.localizedStandardContains(q) || $0.overview.localizedStandardContains(q)
            || $0.category.localizedStandardContains(q) || $0.subcategory.localizedStandardContains(q)
        }
        let byCategory = Dictionary(grouping: shown, by: \.category)
        return byCategory.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { cat in
            let bySub = Dictionary(grouping: byCategory[cat]!, by: \.subcategory)
            let subs = bySub.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { sub in
                SubcategoryNode(name: sub, topics: bySub[sub]!.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending })
            }
            return CategoryNode(name: cat, subs: subs)
        }
    }

    func refreshInboxCount() { pending = SharedStore.loadInbox() }

    func removePending(_ id: UUID) {
        SharedStore.removeFromInbox(id: id)
        refreshInboxCount()
    }

    /// 공유 확장이 사전을 바꿨을 수 있으니 파일에서 다시 읽는다
    func reload() {
        guard !isWorking else { return }
        topics = SharedStore.loadTopics()
        refreshInboxCount()
    }

    /// 마지막으로 정리된 항목 경로 (예: "식물 › 나무 › 단풍")
    var lastResult: String?

    // MARK: 오프라인

    /// 네트워크 연결 여부. 오프라인이면 공유 항목은 대기열에 두고, 연결되면 자동으로 정리한다.
    var isOnline = true
    @ObservationIgnored private var monitor: NWPathMonitor?

    func startNetworkMonitor() {
        guard monitor == nil else { return }
        let m = NWPathMonitor()
        m.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                guard let self else { return }
                let wasOffline = !self.isOnline
                self.isOnline = path.status == .satisfied
                if wasOffline && self.isOnline { await self.processInbox() }
            }
        }
        m.start(queue: DispatchQueue(label: "mywiki.network"))
        monitor = m
    }

    // MARK: 추가 · 대기열 처리

    func addManually(text: String, url: String?, note: String?) async {
        SharedStore.appendToInbox(InboxItem(text: text, url: url?.isEmpty == true ? nil : url, note: note?.isEmpty == true ? nil : note))
        refreshInboxCount()
        addedCount += 1
        await processInbox()
    }

    /// 질문을 대기열에 저장한다 (한 줄에 하나). 온라인이면 바로, 오프라인이면 연결될 때 검색·정리한다.
    func addQuestions(_ text: String) async {
        let questions = text.split(whereSeparator: \.isNewline).map { String($0).trimmed }.filter { !$0.isEmpty }
        guard !questions.isEmpty else { return }
        for q in questions {
            // 영상·대화 공유 링크를 질문 칸에 넣어도 링크로 정리한다
            let isLink = YouTubeTranscript.videoID(in: q) != nil || ConversationPage.link(text: "", url: q) != nil
            SharedStore.appendToInbox(isLink ? InboxItem(text: "", url: q) : InboxItem(text: "", question: q))
        }
        refreshInboxCount()
        addedCount += 1
        await processInbox()
    }

    /// 공유 확장이 넣어둔 항목을 하나씩 분류·정리해 사전에 반영
    /// - autoTidy: 끝난 뒤 중복 병합·분류 통일을 자동으로 할지 (공유 화면에서는 빠르게 닫히도록 false)
    func processInbox(autoTidy: Bool = true) async {
        guard !isWorking else { return }
        refreshInboxCount()
        guard isOnline else { return }   // 오프라인: 연결되면 자동 처리
        if pending.isEmpty {
            if autoTidy { await tidyIfNeeded() }
            return
        }
        defer { if autoTidy { Task { await self.tidyIfNeeded() } } }
        await work {
            let gemini = try self.service()
            var done = 0
            var skipped = Set<UUID>()   // 읽지 못한 대화 링크는 대기열에 남기고 건너뛴다
            // 정리하는 동안 새로 담긴 항목까지 처리한다
            while let item = SharedStore.loadInbox().first(where: { !skipped.contains($0.id) }) {
                self.refreshInboxCount()
                self.status = String(localized: "공유된 내용 정리 중… (\(done + 1)/\(done + self.pendingCount))")
                do {
                    try await self.integrate(item, gemini: gemini)
                } catch ShareContentError.noContent {
                    // 본문도 검색어도 없는 공유는 버리고 다음 항목 계속
                    self.errorMessage = ShareContentError.noContent.localizedDescription
                } catch ShareContentError.unreadableLink, ShareContentError.noCaptions {
                    self.errorMessage = ShareContentError.unreadableLink.localizedDescription
                    skipped.insert(item.id)
                    continue
                }
                self.removePending(item.id)
                done += 1
            }
        }
    }

    private struct ClassifiedItem: Decodable {
        let question, content, category, subcategory, title, existingTopicId: String
    }
    private struct ClassifyResult: Decodable { let items: [ClassifiedItem] }

    private func integrate(_ item: InboxItem, gemini: any LLMClient) async throws {
        var item = item
        var text = item.text.trimmed
        // AI 대화 공유 링크는 페이지를 열어 대화 내용을 읽는다
        var isConversation = false
        var videoTitle: String?
        // YouTube 영상은 자막을 받아 정리한다 (자막이 없으면 함께 넘어온 본문이 충분할 때만 그것으로)
        if let id = YouTubeTranscript.videoID(in: item.url) ?? (text.count < 500 ? YouTubeTranscript.videoID(in: text) : nil) {
            status = String(localized: "영상 자막을 받는 중…")
            do {
                let video = try await YouTubeTranscript.fetch(id: id, maxChars: provider == .groq ? 18000 : 30000)
                videoTitle = video.title
                text = "영상 제목: \(video.title)\n채널: \(video.channel)\n영상 설명: \(video.description)\n자막:\n\(video.text)"
                item.url = YouTubeTranscript.watchURL(id)
                isConversation = true
            } catch YouTubeTranscript.Failure.noCaptions {
                guard text.count > 200 else { throw ShareContentError.noCaptions }
            } catch {
                guard text.count > 200 else { throw ShareContentError.unreadableLink }
            }
        } else if let link = ConversationPage.link(text: text, url: item.url) {
            status = String(localized: "공유된 대화를 읽는 중…")
            guard let body = await ConversationPage.read(link) else { throw ShareContentError.unreadableLink }
            text = body
            item.url = link.absoluteString
            isConversation = true
        }
        var query = item.question ?? GoogleURL.query(from: item.url)
        // share.google 같은 짧은 링크는 따라가서 최종 google.com/search?q= 에서 검색어를 꺼낸다
        if query == nil, let s = item.url, let u = URL(string: s), u.host?.contains("google") == true,
           let final = try? await URLSession.shared.data(from: u).1.url {
            query = GoogleURL.query(from: final.absoluteString)
        }
        guard !text.isEmpty || query != nil else { throw ShareContentError.noContent }

        var sources: [SourceLink] = []
        if let url = item.url {
            let fallback = videoTitle.map { "YouTube: \($0)" } ?? (URL(string: url)?.host ?? url)
            sources.append(SourceLink(title: query.map { String(localized: "Google 검색: \($0)") } ?? fallback, url: url))
        }
        if item.url == nil, let q = item.question {
            var c = URLComponents(string: "https://www.google.com/search")
            c?.queryItems = [URLQueryItem(name: "q", value: q), URLQueryItem(name: "udm", value: "50")]
            if let url = c?.url?.absoluteString {
                sources.append(SourceLink(title: String(localized: "Google 검색: \(q)"), url: url))
            }
        }
        let base = provider == .groq ? 4500 : 12000
        // 긴 글(대화·영상 자막 등)은 토막으로 나눠 차례로 정리해 빠지는 내용이 없게 한다
        let chunks = text.isEmpty ? [""] : Self.chunks(text, size: base, maxCount: 10)
        let intro = text.isEmpty
            ? "공유된 본문이 없다. 위 검색어 질문에 대해 정확히 알려진 사실만으로 content를 직접 작성하라."
            : (videoTitle != nil ? "공유된 YouTube 영상의 제목·설명·자막이다. 영상이 전하는 내용을 주제별로 정리하고, 자막의 오타나 말버릇은 바로잡아라."
               : isConversation ? "공유된 AI 대화다. 대화에서 다룬 모든 주제를 빠짐없이 정리하라."
               : "공유된 내용:")
        var made = 0

        for (n, chunk) in chunks.enumerated() {
            if chunks.count > 1 { status = String(localized: "내용 정리 중… (\(n + 1)/\(chunks.count))") }
            func makePrompt(_ limit: Int) -> String {
                """
                아래는 사용자가 Google 검색·AI 답변·대화·영상·웹페이지에서 공유한 내용이다.
                할 일:
                1) 내용에 서로 다른 주제가 여러 개면 주제마다 items에 항목을 따로 만들어라. 하나의 주제만 있으면 항목은 하나다. 빠뜨리는 주제가 없게 하라.
                2) 항목마다 content: 화면에 섞여 들어온 잔여 문구(예: "AI 개요", "블로그 +3", "더보기", 메뉴, 광고, "무엇이든 물어보세요", 출처 배지)를 지우고 사실 정보만 한국어 위키 문체로 정리하라. 마크다운 기호(#, **)는 쓰지 말고 짧은 문단과 "• " 목록만 사용하라.
                3) 항목마다 question: 사용자가 궁금했던 것을 한 문장 질문으로 쓰라. 검색어가 있으면 그대로 사용하라.
                4) 항목마다 분류: category(대분류: 동물, 식물, 과학, 역사, 기술, 관광 등), subcategory(중분류), title(소분류 = 짧은 위키 표제어, 예: "단풍", "광합성").
                   - 기존 분류명과 의미가 같으면 반드시 기존 이름을 그대로 쓰라. 동의어 분류를 새로 만들지 마라.
                   - 기존 항목 중 같은 대상·개념의 항목이 있으면 existingTopicId에 그 id를, 없으면 빈 문자열을 넣어라.
                검색어: \(query ?? "없음")
                출처 주소: \(item.url ?? "없음")
                사용자 메모: \(item.note ?? "없음")
                \(chunks.count > 1 ? "아래는 긴 글의 \(n + 1)/\(chunks.count) 부분이다. 이 부분에 있는 주제만 정리하라.\n" : "")\(intro)
                \(chunk.prefix(limit))
                """
            }
            // 무료 한도가 작은 제공사(Groq는 분당 8,000토큰)에서 "너무 크다(413)"가 나면 절반씩 줄여 다시 시도
            var limit = base
            var attempt = 0
            let result: ClassifyResult
            while true {
                do {
                    result = try await gemini.generateJSON(prefix: cachedPrefix, makePrompt(limit), schema: Self.classifySchema, as: ClassifyResult.self)
                    break
                } catch OpenAICompatibleError.http(_, 413, _) where attempt < 2 {
                    attempt += 1; limit /= 2
                }
            }
            for r in result.items where !r.title.trimmed.isEmpty && !r.content.trimmed.isEmpty {
                try await apply(r, sources: sources, gemini: gemini)
                made += 1
            }
        }
        if made > 1 { lastResult = String(localized: "\(made)개 항목으로 나눠 정리했습니다") }
        if made == 0 { throw ShareContentError.noContent }
    }

    /// 단락 경계에서 size 글자 안팎으로 나눈다 (너무 길면 앞쪽 maxCount토막만)
    private static func chunks(_ text: String, size: Int, maxCount: Int) -> [String] {
        var result: [String] = []
        var current = ""
        for paragraph in text.split(separator: "\n", omittingEmptySubsequences: true) {
            var p = Substring(paragraph)
            while p.count > size { // 단락 하나가 너무 길면 강제로 자른다
                if !current.isEmpty { result.append(current); current = "" }
                result.append(String(p.prefix(size))); p = p.dropFirst(size)
            }
            if current.count + p.count + 1 > size, !current.isEmpty { result.append(current); current = "" }
            current += (current.isEmpty ? "" : "\n") + p
        }
        if !current.isEmpty { result.append(current) }
        return Array(result.prefix(maxCount))
    }

    /// 분류된 항목 하나를 사전에 넣는다 (같은 항목이 있으면 합침)
    private func apply(_ r: ClassifiedItem, sources: [SourceLink], gemini: any LLMClient) async throws {
        let entry = WikiEntry(question: r.question, content: r.content, sources: sources)
        if let idx = topics.firstIndex(where: { sameID($0, r.existingTopicId) }) {
            status = String(localized: "\"\(topics[idx].title)\" 항목에 합치는 중…")
            topics[idx].entries.append(entry)
            // 피드백·스타일을 반영해 개요를 다시 쓰고, 개요에 흡수된 기록 본문은 비워 내용이 쌓이지 않게 한다
            topics[idx].overview = try await rewriteOverview(topics[idx], gemini: gemini, extra: nil)
            compactEntries(at: idx)
            topics[idx].updated = .now
            lastResult = String(localized: "\(topics[idx].category) › \(topics[idx].subcategory) › \(topics[idx].title) (기존 항목에 추가)")
        } else {
            var newEntry = entry
            newEntry.content = ""   // 본문은 개요가 곧 내용 — 중복 저장하지 않음
            var topic = WikiTopic(category: r.category.trimmed, subcategory: r.subcategory.trimmed,
                                  title: r.title.trimmed, overview: r.content, entries: [newEntry])
            status = String(localized: "위키백과 요약 찾는 중…")
            topic.wikipedia = await WikipediaService.summary(for: topic.title)
            topics.append(topic)
            Self.defaults.set(Self.defaults.integer(forKey: "newSinceTidy") + 1, forKey: "newSinceTidy")   // 5개 쌓이면 자동 정리
            lastResult = String(localized: "\(r.category.trimmed) › \(r.subcategory.trimmed) › \(r.title.trimmed) (새 항목)")
        }
        save()
    }

    // MARK: 피드백 → 다시 정리

    private struct FeedbackResult: Decodable { let overview, category, subcategory, title: String }

    func applyFeedback(_ text: String, to id: UUID) async {
        guard let idx = topics.firstIndex(where: { $0.id == id }) else { return }
        topics[idx].feedback.append(FeedbackNote(text: text))
        save()
        await work {
            self.status = String(localized: "피드백을 반영해 다시 정리 중…")
            let t = self.topics[idx]
            let prompt = """
            MyWiki 항목을 사용자의 피드백에 맞게 고쳐라.
            - overview: 기록 전체를 근거로 다시 쓴 한국어 위키 개요. 마크다운 기호 없이 짧은 문단과 "• " 목록만.
            - 피드백이 분류나 제목 변경을 요구하면 category/subcategory/title을 바꾸고, 아니면 그대로 두라.
            - 기록에 없는 사실을 지어내지 마라. 피드백이 '틀렸다'고 지적한 내용은 고치거나 지워라.
            \(self.styleGuideBlock)
            현재 분류: \(t.category) › \(t.subcategory) › \(t.title)
            현재 개요:
            \(t.overview)
            기록:
            \(self.entriesText(t))
            이전 피드백: \(t.feedback.dropLast().map(\.text).joined(separator: " / "))
            새 피드백: \(text)
            """
            let gemini = try self.service()
            let r = try await gemini.generateJSON(prompt, schema: Self.feedbackSchema, as: FeedbackResult.self)
            self.topics[idx].overview = r.overview
            self.topics[idx].category = r.category.trimmed
            self.topics[idx].subcategory = r.subcategory.trimmed
            self.topics[idx].title = r.title.trimmed
            self.compactEntries(at: idx)
            self.topics[idx].updated = .now
            self.save()
        }
    }

    // MARK: 전체 재정리 (중복 병합 · 분류 통일)

    private struct ReorganizeResult: Decodable {
        struct Merge: Decodable { let keepId: String; let mergeIds: [String] }
        struct Update: Decodable { let id, category, subcategory, title: String }
        let merges: [Merge]
        let updates: [Update]
    }

    func reorganize() async {
        guard topics.count > 1 else { return }
        await work {
            self.status = String(localized: "사전 전체를 다시 정리하는 중…")
            let gemini = try self.service()
            let prompt = """
            위 기존 항목 목록을 정리하는 계획을 세워라.
            - merges: 같은 대상·개념을 다루는 중복 항목 묶음. keepId에 남길 항목, mergeIds에 합쳐서 없앨 항목들.
            - updates: 분류명이 제각각인 것(예: "동물"과 "동물류")을 하나로 통일하거나, 잘못 분류된 항목을 옮기거나, 제목을 더 나은 표제어로 바꿀 항목만.
            - 아래 분류 규칙에 어긋나는 subcategory도 updates에 넣어 고쳐라.
            - 바꿀 것이 없으면 빈 배열. 확실한 경우만 제안하라.
            """
            let plan = try await gemini.generateJSON(prefix: self.cachedPrefix, prompt, schema: Self.reorganizeSchema, as: ReorganizeResult.self)

            for u in plan.updates {
                guard let i = self.topics.firstIndex(where: { self.sameID($0, u.id) }) else { continue }
                self.topics[i].category = u.category.trimmed
                self.topics[i].subcategory = u.subcategory.trimmed
                self.topics[i].title = u.title.trimmed
            }
            for m in plan.merges {
                guard let keep = self.topics.firstIndex(where: { self.sameID($0, m.keepId) }) else { continue }
                let others = self.topics.filter { t in m.mergeIds.contains(where: { self.sameID(t, $0) }) && !self.sameID(t, m.keepId) }
                guard !others.isEmpty else { continue }
                self.status = String(localized: "\"\(self.topics[keep].title)\" 항목으로 합치는 중…")
                self.topics[keep].entries += others.flatMap(\.entries)
                self.topics[keep].feedback += others.flatMap(\.feedback)
                self.topics[keep].overview = try await self.rewriteOverview(self.topics[keep], gemini: gemini,
                    extra: others.map(\.overview).joined(separator: "\n\n"))
                self.compactEntries(at: keep)
                self.topics[keep].updated = .now
                let ids = Set(others.map(\.id))
                self.topics.removeAll { ids.contains($0.id) }
            }
            self.save()
            Self.defaults.set(0, forKey: "newSinceTidy")   // 수동·자동 정리 모두 카운트를 되돌린다
        }
    }

    /// 새 항목이 생긴 뒤 한 번만 전체 정리(중복 병합·분류 통일)를 자동 실행
    /// 새 항목이 이만큼 쌓이면 자동 정리 (비용 절약)
    static let tidyThreshold = 5

    func tidyIfNeeded() async {
        guard Self.defaults.integer(forKey: "newSinceTidy") >= Self.tidyThreshold, !isWorking, errorMessage == nil else { return }
        if topics.count >= 2 { await reorganize() }
        if errorMessage == nil { Self.defaults.set(0, forKey: "newSinceTidy") }
    }

    /// 개요에 흡수된 기록은 질문·출처만 남기고 본문을 비운다
    private func compactEntries(at idx: Int) {
        for i in topics[idx].entries.indices { topics[idx].entries[i].content = "" }
    }

    // MARK: 샘플

    /// 처음 한 번만 샘플 테크 지식을 넣고, 온라인이면 위키백과 요약(이미지 포함)을 조용히 붙인다
    func seedSamplesIfNeeded() async {
        guard !Self.defaults.bool(forKey: "seededSamples") else { return }
        Self.defaults.set(true, forKey: "seededSamples")
        let existing = Set(topics.map(\.title))
        let new = SampleData.topics.filter { !existing.contains($0.title) }
        guard !new.isEmpty else { return }
        topics += new
        save()
        guard isOnline else { return }
        for t in new {
            guard let summary = await WikipediaService.summary(for: t.title),
                  let i = topics.firstIndex(where: { $0.id == t.id }) else { continue }
            topics[i].wikipedia = summary
            save()
        }
    }

    // MARK: 위키백과

    func fetchWikipedia(for id: UUID) async {
        guard let i = topics.firstIndex(where: { $0.id == id }) else { return }
        let title = topics[i].title
        let summary = await WikipediaService.summary(for: title)
        guard let j = topics.firstIndex(where: { $0.id == id }) else { return }
        topics[j].wikipedia = summary
        save()
        if summary == nil { errorMessage = String(localized: "위키백과에서 \"\(title)\" 문서를 찾지 못했습니다.") }
    }

    // MARK: 편집 · 삭제

    func update(_ topic: WikiTopic) {
        guard let i = topics.firstIndex(where: { $0.id == topic.id }) else { return }
        topics[i] = topic
        topics[i].updated = .now
        save()
    }

    /// 질문 기록 하나 삭제 (개요는 그대로 둔다)
    func deleteEntry(_ entryID: UUID, from topicID: UUID) {
        guard let i = topics.firstIndex(where: { $0.id == topicID }) else { return }
        topics[i].entries.removeAll { $0.id == entryID }
        topics[i].updated = .now
        save()
    }

    func delete(_ id: UUID) {
        topics.removeAll { $0.id == id }
        save()
    }

    func deleteAll() {
        topics = []
        save()
    }

    // MARK: 내부

    private func rewriteOverview(_ t: WikiTopic, gemini: any LLMClient, extra: String?) async throws -> String {
        let prompt = """
        MyWiki 항목 "\(t.title)"의 개요를 아래 기록 전체를 근거로 다시 써라.
        - 중복을 없애고 새 정보를 통합한 한국어 위키 문체. 마크다운 기호 없이 짧은 문단과 "• " 목록만.
        - 기록에 없는 사실을 지어내지 마라.
        - 사용자 피드백을 반드시 지켜라: \(t.feedback.map(\.text).joined(separator: " / ").ifEmpty("없음"))
        \(styleGuideBlock)
        기존 개요:
        \(t.overview)
        \(extra.map { "함께 합칠 다른 개요:\n\($0)" } ?? "")
        기록:
        \(entriesText(t))
        """
        return try await gemini.generateText(prompt).trimmed
    }

    private func work(_ job: @escaping () async throws -> Void) async {
        isWorking = true
        defer { isWorking = false; status = "" }
        do {
            try await job()
            successCount += 1
        } catch {
            errorMessage = error.localizedDescription
        }
        refreshInboxCount()
    }

    private func service() throws -> any LLMClient { try provider.client(apiKey: apiKey, model: model) }

    private func save() { SharedStore.saveTopics(topics) }

    /// 모든 정리 프롬프트에 붙는 표기 규칙 + 사용자 지침
    private var styleGuideBlock: String {
        let names = "표기 규칙: 한국어로 쓸 때 고유명사(인명·지명·기관·기업·제품·작품명 등)는 처음 나올 때 괄호로 영문을 병기하라. 예: 아이작 뉴턴(Isaac Newton), 엔비디아(NVIDIA). title이 고유명사면 title에도 병기하라. category·subcategory와 일반명사에는 붙이지 말고, 영문 표기가 확실하지 않으면 생략하라."
        let places = "분류 규칙: category가 관광·여행이면 subcategory는 반드시 그 대상이 있는 도시 이름으로 하라(예: 관광 › 마드리드). 도시를 특정할 수 없으면 나라 이름을 쓰라."
        let rules = "\(names)\n\(places)"
        return styleGuide.trimmed.isEmpty ? rules : "\(rules)\n사용자의 정리 스타일 지침(항상 따를 것): \(styleGuide.trimmed)"
    }

    /// 목록에는 짧은 id(앞 8자)만 보내 토큰을 아낀다
    private func sameID(_ topic: WikiTopic, _ short: String) -> Bool {
        short.count >= 8 && topic.id.uuidString.hasPrefix(short)
    }

    /// 항목 목록은 매번 거의 같아서 맨 앞에 두면 Claude 프롬프트 캐시로 입력 단가가 크게 줄어든다 (분류·정리가 같은 앞부분을 쓴다)
    private var cachedPrefix: String {
        "너는 사용자의 개인 MyWiki 편집자다.\n\(styleGuideBlock)\n기존 항목: \(indexJSON())"
    }

    private func indexJSON() -> String {
        let rows = topics.map { ["id": String($0.id.uuidString.prefix(8)), "category": $0.category, "subcategory": $0.subcategory, "title": $0.title] }
        let data = (try? JSONSerialization.data(withJSONObject: rows)) ?? Data()
        return String(data: data, encoding: .utf8) ?? "[]"
    }

    private func entriesText(_ t: WikiTopic) -> String {
        t.entries.map { "Q: \($0.question)\n\($0.content)" }.joined(separator: "\n---\n").prefix(15000).description
    }

    // MARK: JSON 스키마

    private static let str: [String: Any] = ["type": "STRING"]
    private static let classifySchema: [String: Any] = [
        "type": "OBJECT",
        "properties": ["items": ["type": "ARRAY", "items": [
            "type": "OBJECT",
            "properties": ["question": str, "content": str, "category": str, "subcategory": str, "title": str, "existingTopicId": str],
            "required": ["question", "content", "category", "subcategory", "title", "existingTopicId"]
        ]]],
        "required": ["items"]
    ]
    private static let feedbackSchema: [String: Any] = [
        "type": "OBJECT",
        "properties": ["overview": str, "category": str, "subcategory": str, "title": str],
        "required": ["overview", "category", "subcategory", "title"]
    ]
    private static let reorganizeSchema: [String: Any] = [
        "type": "OBJECT",
        "properties": [
            "merges": ["type": "ARRAY", "items": [
                "type": "OBJECT",
                "properties": ["keepId": str, "mergeIds": ["type": "ARRAY", "items": str]],
                "required": ["keepId", "mergeIds"]
            ]],
            "updates": ["type": "ARRAY", "items": [
                "type": "OBJECT",
                "properties": ["id": str, "category": str, "subcategory": str, "title": str],
                "required": ["id", "category", "subcategory", "title"]
            ]]
        ],
        "required": ["merges", "updates"]
    ]
}

enum ShareContentError: LocalizedError {
    case noContent, unreadableLink, noCaptions
    var errorDescription: String? {
        switch self {
        case .noContent:
            String(localized: "공유된 항목에 본문도 검색어도 없어 정리하지 못했습니다. 답변 텍스트를 선택해 공유하거나 + 버튼으로 붙여넣으세요.")
        case .noCaptions:
            String(localized: "이 영상은 자막이 없거나 비공개라 읽지 못했습니다. 대기 목록에 남겼으니 영상 설명이나 내용을 복사해 + 버튼으로 붙여넣으세요.")
        case .unreadableLink:
            String(localized: "대화 링크의 내용을 읽지 못해 대기 목록에 남겼습니다. 대화를 복사해 + 버튼으로 붙여넣거나 잠시 후 다시 시도하세요.")
        }
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
