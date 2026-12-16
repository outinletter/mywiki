import SwiftUI

enum AppTab: Hashable { case library, recent, news, search }

extension EnvironmentValues {
    /// 어느 화면에서든 설정 시트를 여는 동작
    @Entry var openSettings: () -> Void = {}
    /// 다른 탭으로 이동
    @Entry var selectTab: (AppTab) -> Void = { _ in }
}

/// 하단 탭(HIG): 사전 · 최근 · 시사 · 검색을 한 묶음으로 균형 있게 배치.
/// 설정은 자주 쓰지 않는 기능이라 탭에서 빼고 내비게이션 바의 톱니 버튼 → 시트로 연다.
/// iPad에서는 sidebarAdaptable로 사이드바가 된다.
struct ContentView: View {
    @Environment(WikiStore.self) private var store
    @State private var tab: AppTab = .library
    @State private var showSettings = false

    var body: some View {
        TabView(selection: $tab) {
            Tab("사전", systemImage: "house", value: AppTab.library) {
                LibraryView()
            }
            Tab("최근", systemImage: "clock", value: AppTab.recent) {
                RecentView()
            }
            .badge(store.pendingCount)
            Tab("시사", systemImage: "newspaper", value: AppTab.news) {
                NewsView()
            }
            Tab("검색", systemImage: "magnifyingglass", value: AppTab.search) {
                SearchView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .modifier(MinimizeTabBarOnScroll())
        .environment(\.openSettings, { showSettings = true })
        .environment(\.selectTab, { tab = $0 })
        .sheet(isPresented: $showSettings) { SettingsView() }
        .alert("문제가 생겼습니다", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } })
        ) {
            Button("설정 열기") { showSettings = true }
            Button("확인", role: .cancel) {}
        } message: {
            Text(store.errorMessage ?? "")
        }
        .sensoryFeedback(.success, trigger: store.successCount)
        .onAppear { if store.apiKey.isEmpty { showSettings = true } }
        .task { await store.seedSamplesIfNeeded() }
        .onOpenURL { _ in
            // 공유 확장에서 mywiki://process 로 넘어오면 최근 탭에서 바로 정리
            tab = .recent
            store.reload()
            Task { await store.processInbox() }
        }
        .preferredColorScheme(store.theme.colorScheme)
        .tint(Theme.accent)
    }
}

// MARK: - 공용 구성요소

extension View {
    /// 키보드 위 오른쪽의 "키보드 닫기" 버튼. 화면(NavigationStack 안)마다 한 번만 붙인다.
    func keyboardDismissButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("키보드 닫기", systemImage: "keyboard.chevron.compact.down") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

/// 정리 진행 중 / 대기열 안내 배너
struct WorkStatusBanner: View {
    @Environment(WikiStore.self) private var store

    var body: some View {
        if store.isWorking {
            HStack(spacing: 12) {
                ProgressView()
                Text(store.status.isEmpty ? "정리 중…" : store.status)
                    .font(.callout)
                Spacer()
            }
            .padding()
            .background(.thinMaterial, in: .rect(cornerRadius: 14))
            .accessibilityElement(children: .combine)
        } else if !store.isOnline {
            HStack(spacing: 12) {
                Image(systemName: "wifi.slash")
                Text(store.pendingCount > 0
                     ? "오프라인 · 공유된 \(store.pendingCount)개는 연결되면 자동으로 정리됩니다"
                     : "오프라인 · 저장된 사전은 그대로 볼 수 있습니다")
                    .font(.callout)
                Spacer()
            }
            .padding()
            .background(.thinMaterial, in: .rect(cornerRadius: 14))
            .accessibilityElement(children: .combine)
        } else if store.pendingCount > 0 {
            Button {
                Task { await store.processInbox() }
            } label: {
                HStack {
                    Image(systemName: "tray.and.arrow.down.fill")
                    Text("공유된 항목 \(store.pendingCount)개 정리하기")
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption)
                }
                .padding()
                .frame(minHeight: 44)
                .background(Color.accentColor.opacity(0.12), in: .rect(cornerRadius: 14))
            }
            .buttonStyle(.plain)
        }
    }
}

extension WikiTopic {
    /// 클립보드에 복사할 글
    var copyText: String { "\(title)\n\(overview)" }
}

/// 목록에서 길게 눌러 복사
struct CopyButton: View {
    let text: String
    var body: some View {
        Button("복사", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
    }
}

/// 항목 한 줄: 제목 + 개요 미리보기 + 메타
struct TopicRow: View {
    let topic: WikiTopic
    var showsPath = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if showsPath {
                Text("\(topic.category) › \(topic.subcategory)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text(topic.title).font(.headline)
            Text(topic.overview)
                .font(.subheadline).foregroundStyle(.secondary)
                .lineLimit(2)
            HStack(spacing: 10) {
                Label("\(topic.entries.count)", systemImage: "text.bubble")
                Text(topic.updated, format: .relative(presentation: .named))
            }
            .font(.caption).foregroundStyle(.tertiary)
            .labelStyle(.titleAndIcon)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// 큰 분류 이름 → 아이콘·색
enum CategoryStyle {
    static func icon(_ name: String) -> String {
        let map: [(String, String)] = [
            ("동물", "pawprint.fill"), ("식물", "leaf.fill"), ("나무", "tree.fill"), ("과학", "atom"),
            ("물리", "atom"), ("화학", "flask.fill"), ("생물", "allergens"), ("우주", "sparkles"), ("천문", "moon.stars.fill"),
            ("지구", "globe.asia.australia.fill"), ("지리", "map.fill"), ("역사", "building.columns.fill"),
            ("기술", "cpu.fill"), ("컴퓨터", "laptopcomputer"), ("건강", "heart.fill"), ("의학", "cross.case.fill"),
            ("음식", "fork.knife"), ("요리", "frying.pan.fill"), ("언어", "character.book.closed.fill"),
            ("예술", "paintpalette.fill"), ("음악", "music.note"), ("경제", "chart.line.uptrend.xyaxis"),
            ("사회", "person.3.fill"), ("스포츠", "figure.run"), ("여행", "airplane"), ("수학", "function")
        ]
        // 배경 없이 윤곽선 아이콘만 쓰도록 .fill 변형은 제거
        return (map.first { name.contains($0.0) }?.1 ?? "book").replacingOccurrences(of: ".fill", with: "")
    }

    /// 밝은 파스텔 (배경, 진한 글자) — 민트, 피치, 하늘, 라벤더, 핑크, 레몬, 세이지, 코랄
    private typealias RGB = (Double, Double, Double)
    private static let pastels: [(bg: RGB, ink: RGB)] = [
        ((0.74, 0.93, 0.85), (0.10, 0.45, 0.33)), ((1.00, 0.85, 0.73), (0.62, 0.31, 0.08)),
        ((0.76, 0.87, 1.00), (0.13, 0.33, 0.66)), ((0.86, 0.80, 1.00), (0.38, 0.24, 0.70)),
        ((1.00, 0.80, 0.87), (0.66, 0.18, 0.38)), ((1.00, 0.95, 0.70), (0.52, 0.42, 0.02)),
        ((0.82, 0.91, 0.76), (0.25, 0.43, 0.14)), ((1.00, 0.78, 0.74), (0.66, 0.22, 0.16))
    ]
    private static func index(_ name: String) -> Int {
        name.unicodeScalars.reduce(0) { $0 + Int($1.value) } % pastels.count
    }
    /// 파스텔 배경색 (어두운 테마에서는 같은 색을 낮은 밝기로)
    static func color(_ name: String) -> Color {
        let l = pastels[index(name)].bg
        return Theme.dynamic(light: l, dark: (l.0 * 0.38, l.1 * 0.38, l.2 * 0.42))
    }
    /// 파스텔 위 글자·아이콘색 (밝게: 진한 색, 어둡게: 파스텔 원색)
    static func ink(_ name: String) -> Color {
        let p = pastels[index(name)]
        return Theme.dynamic(light: p.ink, dark: p.bg)
    }
}

/// iOS 26: 스크롤하면 탭 바를 작게 (읽기 공간 확보)
struct MinimizeTabBarOnScroll: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

/// 공통 툴바: (왼쪽) 설정 · (오른쪽) 전체 다시 정리 · 추가
struct WikiToolbar: ToolbarContent {
    @Environment(WikiStore.self) private var store
    @Environment(\.openSettings) private var openSettings
    @Binding var showAdd: Bool

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button(action: openSettings) { Label("설정", systemImage: "gearshape") }
                .keyboardShortcut(",", modifiers: .command)
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                Task { await store.reorganize() }
            } label: { Label("전체 다시 정리", systemImage: "wand.and.stars") }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(store.isWorking || store.topics.count < 2)
            Button { showAdd = true } label: { Label("추가", systemImage: "plus") }
                .keyboardShortcut("n", modifiers: .command)
        }
    }
}
