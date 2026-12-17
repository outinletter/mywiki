import SwiftUI

struct TopicDetailView: View {
    @Environment(WikiStore.self) private var store
    let topicID: UUID
    @State private var editing: WikiTopic?
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var browser: BrowserRequest?
    @State private var queued = 0
    @State private var showHistory = false

    var body: some View {
        if let topic = store.topic(topicID) {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(topic.category) › \(topic.subcategory)")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text(topic.title).font(.largeTitle.bold()).textSelection(.enabled)
                        SelectableText(topic.overview)
                        Text("기록 \(topic.entries.count)건 · \(topic.updated.formatted(date: .abbreviated, time: .shortened)) 갱신")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(CategoryStyle.color(topic.category).opacity(0.18))

                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("\(topic.title) 관련 검색…", text: $query)
                            .submitLabel(.search)
                            .onSubmit { search(topic) }
                        Button("검색") { search(topic) }
                            .buttonStyle(.borderedProminent)
                            .disabled(query.trimmed.isEmpty)
                    }
                    .frame(minHeight: 44)
                } header: {
                    Text("관련 검색")
                } footer: {
                    if !store.isOnline { Text("오프라인입니다. 검색하면 질문을 저장해 두고 연결되면 정리합니다.") }
                }

                WikipediaSection(topic: topic)

                Section {
                  DisclosureGroup(isExpanded: $showHistory) {
                    ForEach(topic.entries.reversed()) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            SelectableText(entry.question, style: .headline)
                            if !entry.content.isEmpty {
                                SelectableText(entry.content, style: .callout)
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
                    }
                  } label: {
                    Label("질문 기록 \(topic.entries.count)건", systemImage: "text.bubble")
                        .font(.headline)
                        .frame(minHeight: 44)
                  }
                }
            }
            .themedBackground()
            .keyboardDismissButton()
            .fullScreenCover(item: $browser) { BrowserView(query: $0.query) }
            .sensoryFeedback(.success, trigger: queued)
            .navigationTitle(topic.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu {
                    CopyButton(text: topic.copyText)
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

extension TopicDetailView {
    /// 항목 제목을 붙여 검색한다. 오프라인이면 질문으로 저장. 검색창은 비운다.
    private func search(_ topic: WikiTopic) {
        let q = query.trimmed
        guard !q.isEmpty else { return }
        query = ""
        let full = "\(WikipediaService.plainTitle(topic.title)) \(q)"
        if store.isOnline {
            browser = BrowserRequest(query: full)
        } else {
            queued += 1
            Task { await store.addQuestions(full) }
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
                // 이미지가 있으면 글이 이미지 옆과 아래로 흐르게 (빈 여백 없음)
                if let data = wiki.thumbnailData, let image = UIImage(data: data) {
                    WrapImageText(text: wiki.extract, image: image)
                } else {
                    SelectableText(wiki.extract, style: .callout)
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
            .keyboardDismissButton()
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

/// 원하는 부분만 골라 복사할 수 있는 글. "• "로 시작하는 줄은 내어쓰기
struct SelectableText: UIViewRepresentable {
    let text: String
    var style: UIFont.TextStyle = .body
    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ text: String, style: UIFont.TextStyle = .body) {
        self.text = text
        self.style = style
    }

    func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.isEditable = false
        tv.isScrollEnabled = false
        tv.backgroundColor = .clear
        tv.textContainerInset = .zero
        tv.textContainer.lineFragmentPadding = 0
        return tv
    }

    func updateUIView(_ tv: UITextView, context: Context) {
        let font = UIFont.preferredFont(forTextStyle: style)
        let indent = ("• " as NSString).size(withAttributes: [.font: font]).width
        let result = NSMutableAttributedString()
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        for (i, line) in lines.enumerated() {
            let p = NSMutableParagraphStyle()
            p.paragraphSpacing = 6
            if line.hasPrefix("•") { p.headIndent = indent }
            result.append(NSAttributedString(string: line + (i < lines.count - 1 ? "\n" : ""),
                attributes: [.font: font, .foregroundColor: UIColor.label, .paragraphStyle: p]))
        }
        tv.attributedText = result
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? 320
        let fit = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: fit.height)
    }
}

/// 왼쪽 위에 이미지를 두고 글이 이미지 옆과 아래로 감싸 흐르는 텍스트
struct WrapImageText: UIViewRepresentable {
    let text: String
    let image: UIImage
    var imageSize: CGFloat = 84

    func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.isEditable = false
        tv.isScrollEnabled = false
        tv.backgroundColor = .clear
        tv.textContainerInset = .zero
        tv.textContainer.lineFragmentPadding = 0
        tv.adjustsFontForContentSizeCategory = true
        let iv = UIImageView()
        iv.contentMode = .scaleAspectFill
        iv.clipsToBounds = true
        iv.layer.cornerRadius = 10
        iv.tag = 7
        tv.addSubview(iv)
        return tv
    }

    func updateUIView(_ tv: UITextView, context: Context) {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 3
        tv.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont.preferredFont(forTextStyle: .callout),
            .foregroundColor: UIColor.label,
            .paragraphStyle: style
        ])
        if let iv = tv.viewWithTag(7) as? UIImageView {
            iv.image = image
            iv.frame = CGRect(x: 0, y: 2, width: imageSize, height: imageSize)
        }
        tv.textContainer.exclusionPaths = [UIBezierPath(rect: CGRect(x: 0, y: 0, width: imageSize + 12, height: imageSize + 6))]
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? 320
        let fit = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: max(fit.height, imageSize + 4))
    }
}
