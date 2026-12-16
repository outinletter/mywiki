import SwiftUI

/// 최근 탭: 최근 추가한 항목을 날짜별 카드로 (홈과 같은 카드 디자인)
struct RecentView: View {
    @Environment(WikiStore.self) private var store
    @State private var pendingDelete: WikiTopic?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    WorkStatusBanner()
                    ForEach(groups, id: \.title) { group in
                        Text(group.title)
                            .font(.title3.bold())
                            .padding(.top, 10)
                        ForEach(group.topics) { topic in
                            NavigationLink(value: topic.id) { TopicCard(topic: topic) }
                                .buttonStyle(PressableCardStyle())
                                .contextMenu {
                                    CopyButton(text: topic.copyText)
                                    Button(role: .destructive) { pendingDelete = topic } label: {
                                        Label("삭제", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .navigationTitle("최근 추가한 항목")
            .refreshable { await store.processInbox() }
            .navigationDestination(for: UUID.self) { TopicDetailView(topicID: $0) }
            .overlay {
                if store.topics.isEmpty && !store.isWorking {
                    ContentUnavailableView("최근 항목이 없습니다", systemImage: "clock",
                                           description: Text("공유로 담은 내용이 여기에 시간순으로 보입니다."))
                }
            }
            .confirmationDialog("\"\(pendingDelete?.title ?? "")\" 항목을 삭제할까요?",
                                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible) {
                Button("삭제", role: .destructive) { if let t = pendingDelete { store.delete(t.id) } }
            } message: {
                Text("되돌릴 수 없습니다.")
            }
        }
    }

    /// 처음 추가된 시각 기준: 오늘 · 이번 주 · 이전
    private var groups: [(title: String, topics: [WikiTopic])] {
        let cal = Calendar.current
        let sorted = store.topics.sorted { $0.created > $1.created }
        var today: [WikiTopic] = [], week: [WikiTopic] = [], older: [WikiTopic] = []
        for t in sorted {
            if cal.isDateInToday(t.created) { today.append(t) }
            else if let d = cal.dateComponents([.day], from: t.created, to: .now).day, d < 7 { week.append(t) }
            else { older.append(t) }
        }
        return [(String(localized: "오늘"), today), (String(localized: "이번 주"), week), (String(localized: "이전"), older)]
            .filter { !$0.1.isEmpty }
    }
}

/// 검색 탭: 제목·개요·분류 전체 검색
struct SearchView: View {
    @Environment(WikiStore.self) private var store
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    Section("분류 바로가기") {
                        ForEach(store.tree(filter: "")) { category in
                            Button { query = category.name } label: {
                                Label(category.name, systemImage: CategoryStyle.icon(category.name))
                            }
                        }
                    }
                } else {
                    ForEach(results) { topic in
                        NavigationLink(value: topic.id) { TopicRow(topic: topic, showsPath: true) }
                            .contextMenu { CopyButton(text: topic.copyText) }
                    }
                }
            }
            .themedBackground()
            .navigationTitle("검색")
            .searchable(text: $query, prompt: "제목·내용·분류 검색")
            .navigationDestination(for: UUID.self) { TopicDetailView(topicID: $0) }
            .overlay {
                if !query.isEmpty && results.isEmpty { ContentUnavailableView.search(text: query) }
            }
        }
    }

    private var results: [WikiTopic] {
        store.tree(filter: query).flatMap { $0.subs.flatMap(\.topics) }
    }
}
