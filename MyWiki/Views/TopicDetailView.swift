import SwiftUI

struct TopicDetailView: View {
    @Environment(WikiStore.self) private var store
    let topicID: UUID
    @State private var editing: WikiTopic?
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let topic = store.topic(topicID) {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(topic.category) › \(topic.subcategory)")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text(topic.title).font(.largeTitle.bold())
                        Text(topic.overview).textSelection(.enabled)
                        Text("기록 \(topic.entries.count)건 · \(topic.updated.formatted(date: .abbreviated, time: .shortened)) 갱신")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(CategoryStyle.color(topic.category).opacity(0.18))

                WikipediaSection(topic: topic)

                Section("질문 기록") {
                    ForEach(topic.entries.reversed()) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(entry.question).font(.headline)
                            if !entry.content.isEmpty {
                                Text(entry.content).font(.callout).textSelection(.enabled)
                            }
                            ForEach(entry.sources) { source in
                                if let url = URL(string: source.url) {
                                    Link(destination: url) {
                                        Label(source.title, systemImage: "link").font(.caption)
                                    }
                                }
                            }
                            Text(entry.created.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                        .swipeActions {
                            Button(role: .destructive) { store.deleteEntry(entry.id, from: topicID) } label: {
                                Label("기록 삭제", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button(role: .destructive) { store.deleteEntry(entry.id, from: topicID) } label: {
                                Label("기록 삭제", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .themedBackground()
            .navigationTitle(topic.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu {
                    Button { editing = topic } label: { Label("제목·분류 편집", systemImage: "pencil") }
                    Button(role: .destructive) { confirmDelete = true } label: { Label("항목 삭제", systemImage: "trash") }
                } label: {
                    Label("더 보기", systemImage: "ellipsis.circle")
                }
            }
            .sheet(item: $editing) { EditTopicView(topic: $0) }
            .confirmationDialog("\"\(topic.title)\" 항목을 삭제할까요?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("삭제", role: .destructive) { dismiss(); store.delete(topicID) }
            } message: {
                Text("질문 기록 \(topic.entries.count)건이 함께 지워지며 되돌릴 수 없습니다.")
            }
        }
    }
}

/// 위키백과 요약 (CC BY-SA 4.0 — 출처·라이선스 표기)
struct WikipediaSection: View {
    @Environment(WikiStore.self) private var store
    let topic: WikiTopic
    @State private var loading = false

    var body: some View {
        Section {
            if let wiki = topic.wikipedia {
                HStack(alignment: .top, spacing: 12) {
                    if let data = wiki.thumbnailData, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: 72, height: 72)
                            .clipShape(.rect(cornerRadius: 10))
                            .accessibilityHidden(true)
                    } else if let thumb = wiki.thumbnail, let url = URL(string: thumb) {
                        AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.secondary.opacity(0.1) }
                            .frame(width: 72, height: 72)
                            .clipShape(.rect(cornerRadius: 10))
                            .accessibilityHidden(true)
                    }
                    Text(wiki.extract).font(.callout).textSelection(.enabled)
                }
                if let url = URL(string: wiki.url) {
                    Link(destination: url) { Label("위키백과에서 \"\(wiki.title)\" 전체 보기", systemImage: "safari") }
                }
            } else {
                Button {
                    loading = true
                    Task { await store.fetchWikipedia(for: topic.id); loading = false }
                } label: {
                    HStack {
                        Label("위키백과에서 \"\(topic.title)\" 찾기", systemImage: "book")
                        if loading { Spacer(); ProgressView() }
                    }
                }
                .disabled(loading)
            }
        } header: {
            Label("위키백과", systemImage: "book.pages")
        } footer: {
            if topic.wikipedia != nil {
                Text("출처: 한국어 위키백과 · CC BY-SA 4.0 라이선스에 따라 요약을 인용합니다.")
            }
        }
    }
}

struct EditTopicView: View {
    @Environment(WikiStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var topic: WikiTopic

    var body: some View {
        NavigationStack {
            Form {
                TextField("큰 분류", text: $topic.category)
                TextField("세부 분류", text: $topic.subcategory)
                TextField("제목", text: $topic.title)
                Section("개요") {
                    TextEditor(text: $topic.overview).frame(minHeight: 200)
                }
            }
            .navigationTitle("항목 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") { store.update(topic); dismiss() }
                        .disabled(topic.title.trimmed.isEmpty || topic.category.trimmed.isEmpty)
                }
            }
        }
    }
}
