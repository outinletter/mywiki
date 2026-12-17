import SwiftUI
import PhotosUI

/// 사전(홈) 탭: 헤더 · 검색창 · 분류 칩 · 전체 목록(정렬) · 추가 버튼
struct LibraryView: View {
    @Environment(WikiStore.self) private var store
    @Environment(\.openSettings) private var openSettings
    @State private var showAdd = false
    @State private var browser: BrowserRequest?
    @State private var showPhotos = false
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var captured: Data?
    @State private var photoFailed = false
    @State private var query = ""
    @FocusState private var searching: Bool
    @State private var selectedCategory: String?     // nil = 전체
    @State private var sort: SortOrder = .newest

    enum SortOrder: String, CaseIterable, Identifiable {
        case newest, title, count
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .newest: "최신순"
            case .title: "이름순"
            case .count: "기록 많은 순"
            }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    searchField
                    if !query.trimmed.isEmpty { saveQuestionButton }
                    WorkStatusBanner()
                    if !store.pending.isEmpty { pendingList }

                    if store.topics.isEmpty && store.pending.isEmpty && !store.isWorking {
                        emptyState
                    } else {
                        categoryChips
                        section(title: selectedCategory ?? String(localized: "전체 목록")) {
                            Menu {
                                Picker("정렬", selection: $sort) {
                                    ForEach(SortOrder.allCases) { Text($0.title).tag($0) }
                                }
                            } label: {
                                HStack(spacing: 2) { Text(sort.title); Image(systemName: "chevron.down") }
                                    .font(.subheadline.weight(.medium))
                            }
                        } content: {
                            if filtered.isEmpty {
                                ContentUnavailableView.search(text: query)
                            }
                            if selectedCategory == nil {
                                ForEach(filtered) { card($0) }
                            } else {
                                // 분류를 고르면 소분류(도시 등)별로 묶어 보여 준다
                                ForEach(subgroups, id: \.name) { group in
                                    Label("\(group.name) \(group.topics.count)", systemImage: "folder")
                                        .font(.headline)
                                        .foregroundStyle(.secondary)
                                        .padding(.top, 6)
                                        .accessibilityAddTraits(.isHeader)
                                    ForEach(group.topics) { card($0) }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 96)   // 추가 버튼에 가리지 않게
            }
            .background(alignment: .top) { HeaderBackground() }
            .background(Theme.background)
            // 내비게이션 바가 없어 스크롤한 글이 시계와 겹치지 않게 상태 표시줄을 가린다
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: 0).background(Theme.headerTint)
            }
            .keyboardDismissButton()
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await store.processInbox() }
            // 입력 중에는 키보드 닫기 버튼과 겹치지 않게 추가 버튼을 숨긴다
            .overlay(alignment: .bottomTrailing) { if !searching { addButton } }
            .navigationDestination(for: UUID.self) { TopicDetailView(topicID: $0) }
            .navigationDestination(for: CategoryRoute.self) { CategoryView(name: $0.name) }
            .sheet(isPresented: $showAdd) { AddView() }
            .onChange(of: store.addedCount) {
                // 담은 뒤 돌아왔을 때 남아 있는 검색어·분류 때문에 목록이 비어 보이지 않게
                query = ""
                selectedCategory = nil
                searching = false
            }
            .sensoryFeedback(.success, trigger: store.addedCount)
            .fullScreenCover(item: $browser, onDismiss: { query = "" }) { BrowserView(query: $0.query, photo: $0.photo) }
            .photosPicker(isPresented: $showPhotos, selection: $photoItem, matching: .images)
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                photoItem = nil
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        browser = BrowserRequest(photo: data)
                    } else {
                        photoFailed = true
                    }
                }
            }
            .fullScreenCover(isPresented: $showCamera, onDismiss: {
                if let data = captured { captured = nil; browser = BrowserRequest(photo: data) }
            }) {
                CameraPicker { captured = $0 }.ignoresSafeArea()
            }
            .alert("사진을 불러오지 못했습니다", isPresented: $photoFailed) {
                Button("확인", role: .cancel) {}
            } message: {
                Text("인터넷 연결을 확인하거나 다른 사진을 골라 주세요.")
            }
        }
    }

    // MARK: 헤더

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            // 앱 아이콘의 카드 그림만 (배경 박스 없음)
            LogoMark()
                .frame(width: 60, height: 60)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("MyWiki").font(.largeTitle.bold())
                Text("지식을 정리하고, 언제든 찾아보세요")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Menu {
                Button { Task { await store.reorganize() } } label: {
                    Label("전체 다시 정리", systemImage: "wand.and.stars")
                }
                .disabled(store.isWorking || store.topics.count < 2)
                Button { browser = BrowserRequest() } label: { Label("웹 검색", systemImage: "safari") }
                    .keyboardShortcut("l", modifiers: .command)
                Button(action: openSettings) { Label("설정", systemImage: "gearshape") }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .background(Theme.surface, in: .circle)
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
            }
            .accessibilityLabel("더 보기")
        }
        .padding(.top, 8)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("지식 검색하기…", text: $query)
                .focused($searching)
                .submitLabel(.search)
                .onSubmit { if !store.isOnline { saveQuestion() } }
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                    .frame(width: 32, height: 44).contentShape(.rect) }
                    .accessibilityLabel("검색어 지우기")
            }
            Menu {
                Section("사진은 Google로 전송됩니다") {
                    Button("사진 보관함", systemImage: "photo.on.rectangle") { showPhotos = true }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("사진 찍기", systemImage: "camera") { showCamera = true }
                    }
                }
            } label: {
                Image(systemName: "camera").font(.title3).frame(width: 44, height: 44).contentShape(.rect)
            }
            .accessibilityLabel("사진으로 검색")
            Button {
                searching = false
                // 오프라인이면 질문을 저장해 두고 연결되면 검색한다
                if store.isOnline || query.trimmed.isEmpty { browser = BrowserRequest(query: query) } else { saveQuestion() }
            } label: {
                Text("Google")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 38)
                    .background(Theme.accent, in: .capsule)
                    .frame(minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(PressableCardStyle())
            .accessibilityLabel("Google에서 검색")
        }
        .padding(.leading, 16).padding(.trailing, 6)
        .frame(minHeight: 50)
        .background(Theme.surface, in: .capsule)
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }

    // MARK: 질문 저장 · 대기 목록

    private var saveQuestionButton: some View {
        Button(action: saveQuestion) {
            Label(store.isOnline ? "이 질문을 위키에 저장" : "질문 저장 (연결되면 검색)", systemImage: "tray.and.arrow.down")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Theme.surface, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(PressableCardStyle())
    }

    private func saveQuestion() {
        let q = query.trimmed
        guard !q.isEmpty else { return }
        query = ""
        Task { await store.addQuestions(q) }
    }

    private var pendingList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("대기 중 \(store.pendingCount)개").font(.headline)
            ForEach(store.pending) { item in
                HStack(spacing: 10) {
                    Image(systemName: item.question == nil ? "doc.text" : "questionmark.circle")
                        .foregroundStyle(.secondary)
                    Text(item.question ?? (item.text.isEmpty ? item.url ?? "" : item.text))
                        .font(.subheadline).lineLimit(2)
                    Spacer(minLength: 0)
                    Button { store.removePending(item.id) } label: {
                        Image(systemName: "trash").frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .disabled(store.isWorking)
                    .accessibilityLabel("대기 항목 삭제")
                }
                .padding(.leading, 14)
                .background(Theme.surface, in: .rect(cornerRadius: 14))
                .contextMenu { CopyButton(text: item.question ?? (item.text.isEmpty ? item.url ?? "" : item.text)) }
            }
        }
    }

    // MARK: 분류 칩

    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                CategoryChip(name: String(localized: "전체"), icon: "square.grid.2x2",
                             tint: Theme.accent.opacity(0.15), ink: Theme.accent,
                             count: store.topics.count, selected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(store.tree(filter: "")) { cat in
                    CategoryChip(name: cat.name, icon: CategoryStyle.icon(cat.name),
                                 tint: CategoryStyle.color(cat.name), ink: CategoryStyle.ink(cat.name),
                                 count: cat.subs.reduce(0) { $0 + $1.topics.count },
                                 selected: selectedCategory == cat.name) {
                        selectedCategory = selectedCategory == cat.name ? nil : cat.name
                    }
                }
            }
            .padding(.vertical, 4).padding(.horizontal, 2)
        }
        .sensoryFeedback(.selection, trigger: selectedCategory)
    }

    // MARK: 목록

    private func section<Trailing: View, Content: View>(
        title: String, @ViewBuilder trailing: () -> Trailing, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.title3.bold())
                Spacer()
                trailing()
            }
            content()
        }
    }

    private var filtered: [WikiTopic] {
        var list = store.topics
        if let selectedCategory { list = list.filter { $0.category == selectedCategory } }
        let q = query.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter {
                $0.title.localizedStandardContains(q) || $0.overview.localizedStandardContains(q)
                || $0.subcategory.localizedStandardContains(q)
            }
        }
        switch sort {
        case .newest: list.sort { $0.updated > $1.updated }
        case .title: list.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .count: list.sort { $0.entries.count > $1.entries.count }
        }
        return list
    }

    private var subgroups: [(name: String, topics: [WikiTopic])] {
        Dictionary(grouping: filtered, by: \.subcategory)
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
            .map { (name: $0.key, topics: $0.value) }
    }

    private func card(_ topic: WikiTopic) -> some View {
        NavigationLink(value: topic.id) { TopicCard(topic: topic) }
            .buttonStyle(PressableCardStyle())
            .contextMenu { CopyButton(text: topic.copyText) }
    }

    private var addButton: some View {
        Button { showAdd = true } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Theme.accent, in: .circle)
                .shadow(color: Theme.accent.opacity(0.35), radius: 10, y: 5)
        }
        .padding(.trailing, 20).padding(.bottom, 16)
        .keyboardShortcut("n", modifiers: .command)
        .accessibilityLabel("질문·내용 추가")
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("아직 MyWiki가 비어 있습니다", systemImage: "books.vertical")
        } description: {
            Text("Google 앱이나 Safari에서 공유 → MyWiki를 누르면 자동으로 분류되어 여기에 쌓입니다.")
        } actions: {
            Button("직접 붙여넣어 추가") { showAdd = true }
                .buttonStyle(.borderedProminent)
        }
        .padding(.top, 40)
    }
}

struct CategoryRoute: Hashable { let name: String }

struct BrowserRequest: Identifiable {
    let id = UUID()
    var query = ""
    var photo: Data?
}

/// 상단의 옅은 크림색 물결 배경
private struct HeaderBackground: View {
    var body: some View {
        ZStack(alignment: .topTrailing) {
            LinearGradient(colors: [Theme.headerTint, Theme.background], startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(Theme.headerTint)
                .frame(width: 420, height: 420)
                .blur(radius: 30)
                .offset(x: 160, y: -180)
        }
        .frame(height: 380)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// 분류 칩: 아이콘 + 이름 + 개수
private struct CategoryChip: View {
    let name: String
    let icon: String
    let tint: Color
    let ink: Color
    let count: Int
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ink)
                    .frame(width: 38, height: 38)
                HStack(spacing: 6) {
                    Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(selected ? Theme.accent : .primary)
                    Text("\(count)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                .lineLimit(1)
            }
            .padding(.leading, 6).padding(.trailing, 16).padding(.vertical, 3)
            .frame(minHeight: 44)
            .background(selected ? Theme.accent.opacity(0.1) : Theme.surface, in: .capsule)
            .overlay(Capsule().strokeBorder(selected ? Theme.accent.opacity(0.5) : .clear, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// 항목 카드: 썸네일 · 제목 · 한 줄 설명 · 분류와 날짜
struct TopicCard: View {
    let topic: WikiTopic

    var body: some View {
        HStack(spacing: 14) {
            TopicThumbnail(topic: topic, size: 48)
            // 2행: 제목 + 날짜 / 한 줄 설명
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(topic.title).font(.headline).lineLimit(1).foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    Text(topic.updated, format: .dateTime.month(.defaultDigits).day())
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text(firstLine).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(Theme.surface, in: .rect(cornerRadius: 18))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
        .contentShape(.rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }

    private var firstLine: String {
        topic.overview
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "• ").union(.whitespaces)) }
            .first { !$0.isEmpty } ?? ""
    }
}

/// 위키백과 이미지가 있으면 사진, 없으면 파스텔 아이콘
struct TopicThumbnail: View {
    let topic: WikiTopic
    let size: CGFloat

    var body: some View {
        Group {
            if let data = topic.wikipedia?.thumbnailData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Image(systemName: CategoryStyle.icon(topic.category))
                        .font(.system(size: size * 0.38, weight: .semibold))
                        .foregroundStyle(CategoryStyle.ink(topic.category))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size * 0.22))
        .accessibilityHidden(true)
    }
}

/// 누르면 살짝 작아지는 카드 버튼 (즉각적인 시각 피드백)
struct PressableCardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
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
                            .contextMenu { CopyButton(text: topic.copyText) }
                    }
                } header: {
                    Label(sub.name, systemImage: "folder")
                        .foregroundStyle(CategoryStyle.ink(name))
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

/// 앱 아이콘과 같은 로고(돋보기 + 북마크)를 벡터로 그린다. 좌표는 docs/icon-search.swift와 같다
struct LogoMark: View {
    var body: some View {
        Canvas { ctx, size in
            // 그림 영역 (155,150)–(876,876)을 뷰 크기에 맞춤
            let s = min(size.width, size.height) / 730
            ctx.translateBy(x: (size.width - 730 * s) / 2, y: (size.height - 730 * s) / 2)
            ctx.scaleBy(x: s, y: s)
            ctx.translateBy(x: -150, y: -148)

            let lavender = Color.white   // 흰색 테두리 (밝은 배경에서 보이도록 옅은 그림자)
            ctx.addFilter(.shadow(color: .black.opacity(0.22), radius: 10, y: 4))
            var handle = Path()
            handle.move(to: CGPoint(x: 660, y: 660))
            handle.addLine(to: CGPoint(x: 820, y: 820))
            ctx.stroke(handle, with: .color(lavender), style: StrokeStyle(lineWidth: 112, lineCap: .round))

            let lens = Path(ellipseIn: CGRect(x: 190, y: 190, width: 540, height: 540))
            ctx.fill(lens, with: .color(Color(red: 0.74, green: 0.93, blue: 0.85)))
            ctx.stroke(lens, with: .color(lavender), lineWidth: 70)

            for (y, w) in [(410.0, 170.0), (480, 250), (550, 200)] {
                ctx.fill(Capsule().path(in: CGRect(x: 300, y: y, width: w, height: 34)),
                         with: .color(Color(red: 0.10, green: 0.42, blue: 0.31)))
            }

            var bookmark = Path()
            bookmark.addLines([CGPoint(x: 540, y: 150), CGPoint(x: 660, y: 150), CGPoint(x: 660, y: 470),
                               CGPoint(x: 600, y: 420), CGPoint(x: 540, y: 470)])
            bookmark.closeSubpath()
            ctx.fill(bookmark, with: .color(Color(red: 1.0, green: 0.62, blue: 0.35)))
        }
    }
}
