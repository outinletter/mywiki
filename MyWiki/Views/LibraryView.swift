import SwiftUI

/// 사전 탭: 큰 분류 카드 → 분류 화면(세분류별 목록) → 항목
struct LibraryView: View {
    @Environment(WikiStore.self) private var store
    @State private var showAdd = false
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    WorkStatusBanner()

                    let tree = store.tree(filter: "")
                    if tree.isEmpty && !store.isWorking {
                        emptyState
                    } else {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(tree) { category in
                                NavigationLink(value: CategoryRoute(name: category.name)) {
                                    CategoryCard(category: category)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Theme.background)
            .navigationTitle("지식사전")
            .toolbar { WikiToolbar(showAdd: $showAdd) }
            .refreshable { await store.processInbox() }
            .navigationDestination(for: CategoryRoute.self) { CategoryView(name: $0.name) }
            .navigationDestination(for: UUID.self) { TopicDetailView(topicID: $0) }
            .sheet(isPresented: $showAdd) { AddView() }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("아직 지식사전이 비어 있습니다", systemImage: "books.vertical")
        } description: {
            Text("Google 앱이나 Safari에서 공유 → 지식사전을 누르면 자동으로 분류되어 여기에 쌓입니다.")
        } actions: {
            Button("직접 붙여넣어 추가") { showAdd = true }
                .buttonStyle(.borderedProminent)
        }
        .padding(.top, 60)
    }
}

struct CategoryRoute: Hashable { let name: String }

struct CategoryCard: View {
    let category: CategoryNode

    var body: some View {
        let color = CategoryStyle.color(category.name)
        let count = category.subs.reduce(0) { $0 + $1.topics.count }
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: CategoryStyle.icon(category.name))
                .font(.title2)
                .foregroundStyle(CategoryStyle.ink(category.name))
                .frame(width: 44, height: 44)
                .background(Theme.surface.opacity(0.75), in: .rect(cornerRadius: 12))
            Text(category.name)
                .font(.headline)
                .lineLimit(1)
            Text("항목 \(count) · 세분류 \(category.subs.count)")
                .font(.caption).foregroundStyle(.secondary)
            Text(category.subs.map(\.name).joined(separator: ", "))
                .font(.caption2).foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        .padding()
        .background(color.opacity(0.55), in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(color))
        .contentShape(.rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityHint("분류 열기")
    }
}

/// 한 큰 분류 안: 세분류별 섹션 목록
struct CategoryView: View {
    @Environment(WikiStore.self) private var store
    let name: String

    var body: some View {
        let category = store.tree(filter: "").first { $0.name == name }
        List {
            ForEach(category?.subs ?? []) { sub in
                Section {
                    ForEach(sub.topics) { topic in
                        NavigationLink(value: topic.id) { TopicRow(topic: topic) }
                    }
                } header: {
                    Label(sub.name, systemImage: "folder")
                } footer: {
                    Text("\(sub.topics.count)개 항목")
                }
            }
        }
        .listStyle(.insetGrouped)
        .themedBackground()
        .navigationTitle(name)
        .overlay {
            if category == nil { ContentUnavailableView("이 분류에 항목이 없습니다", systemImage: "folder") }
        }
    }
}
