import SwiftUI

/// 최근 탭: 방금 담기거나 갱신된 항목을 날짜별로
struct RecentView: View {
    @Environment(WikiStore.self) private var store
    @State private var showAdd = false

    var body: some View {
        NavigationStack {
            List {
                if store.isWorking || store.pendingCount > 0 || !store.isOnline {
                    Section { WorkStatusBanner() }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
                ForEach(groups, id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.topics) { topic in
                            NavigationLink(value: topic.id) { TopicRow(topic: topic, showsPath: true) }
                                .swipeActions {
                                    Button(role: .destructive) { store.delete(topic.id) } label: {
                                        Label("삭제", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .themedBackground()
            .navigationTitle("최근")
            .toolbar { WikiToolbar(showAdd: $showAdd) }
            .refreshable { await store.processInbox() }
            .navigationDestination(for: UUID.self) { TopicDetailView(topicID: $0) }
            .sheet(isPresented: $showAdd) { AddView() }
            .overlay {
                if store.topics.isEmpty && !store.isWorking {
                    ContentUnavailableView("최근 항목이 없습니다", systemImage: "clock",
                                           description: Text("공유로 담은 내용이 여기에 시간순으로 보입니다."))
                }
            }
        }
    }

    private var groups: [(title: String, topics: [WikiTopic])] {
        let cal = Calendar.current
        let sorted = store.topics.sorted { $0.updated > $1.updated }
        var today: [WikiTopic] = [], week: [WikiTopic] = [], older: [WikiTopic] = []
        for t in sorted {
            if cal.isDateInToday(t.updated) { today.append(t) }
            else if let d = cal.dateComponents([.day], from: t.updated, to: .now).day, d < 7 { week.append(t) }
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
